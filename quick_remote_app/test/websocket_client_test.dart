import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_remote_app/services/websocket_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A PC: a TLS server that accepts the PIN. [upgradeAfter] and [answers]
/// hold it back, as a slow network would.
class _Pc {
  _Pc._(this._server, this.upgradeAfter, this.answers) {
    _server.listen((request) async {
      requests++;
      try {
        await upgradeAfter;
        final ws = await WebSocketTransformer.upgrade(request);
        open.add(ws);
        ws.listen(
          (data) {
            final message = jsonDecode(data as String) as Map<String, dynamic>;
            received.add(message);
            if (message.containsKey('auth') && answers) {
              ws.add(jsonEncode({'type': 'auth', 'status': 'ok'}));
            }
          },
          onDone: () => open.remove(ws),
        );
      } catch (_) {
        // The phone went away before the upgrade.
      }
    });
  }

  static Future<_Pc> start(SecurityContext context, {Future<void>? upgradeAfter, bool answers = true}) async =>
      _Pc._(await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, context), upgradeAfter, answers);

  final HttpServer _server;
  Future<void>? upgradeAfter;
  final bool answers;
  int requests = 0;
  final List<WebSocket> open = [];
  final List<Map<String, dynamic>> received = [];

  int get port => _server.port;
  bool get gotPin => received.any((m) => m.containsKey('auth'));
}

Future<void> _eventually(bool Function() condition, {int seconds = 3}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) fail('condition not met within $seconds s');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 200));

void main() {
  late Directory dir;
  late SecurityContext context;
  late String fingerprint;
  late WebSocketService phone;
  HttpOverrides? overrides;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('qr_client');
    final config = File('${dir.path}/openssl.cnf')..writeAsStringSync('');
    final result = await Process.run(
      'openssl',
      [
        'req', '-x509', '-newkey', 'rsa:2048', '-nodes',
        '-keyout', '${dir.path}/key.pem', '-out', '${dir.path}/cert.pem',
        '-days', '1', '-subj', '/CN=QuickRemoteTest',
      ],
      environment: {'OPENSSL_CONF': config.path},
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    context = SecurityContext()
      ..useCertificateChain('${dir.path}/cert.pem')
      ..usePrivateKey('${dir.path}/key.pem');
    final pem = File('${dir.path}/cert.pem').readAsStringSync();
    final der = base64.decode(pem.replaceAll(RegExp('-----[^-]+-----'), '').replaceAll(RegExp(r'\s'), ''));
    fingerprint = sha256.convert(der).toString();
  });

  tearDownAll(() => dir.delete(recursive: true));

  setUp(() {
    // The widget test binding answers every HttpClient with 400.
    overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    phone = WebSocketService();
  });

  tearDown(() async {
    await phone.disconnect();
    HttpOverrides.global = overrides;
  });

  Future<_Pc> pc({Future<void>? upgradeAfter, bool answers = true}) async {
    final pc = await _Pc.start(context, upgradeAfter: upgradeAfter, answers: answers);
    addTearDown(() => pc._server.close(force: true));
    return pc;
  }

  Future<ConnectionResult> connect(_Pc pc) =>
      phone.connect('127.0.0.1', pc.port, pin: '123456', certFingerprint: fingerprint);

  test('connects and stays connected', () async {
    final computer = await pc();
    expect((await connect(computer)).success, isTrue);
    phone.sendCommand('NEXT');
    await _eventually(() => computer.received.any((m) => m['command'] == 'NEXT'));
    expect(phone.isConnected, isTrue);
  });

  test('disconnect while the connection is opening cancels it', () async {
    final slow = Completer<void>();
    final computer = await pc(upgradeAfter: slow.future);
    final connecting = connect(computer);
    await _eventually(() => computer.requests == 1);

    await phone.disconnect();
    slow.complete();
    final result = await connecting;
    await _settle();

    expect(phone.connectionState, AppConnectionState.disconnected);
    expect(result.success, isFalse);
    expect(result.cancelled, isTrue);
    expect(computer.gotPin, isFalse);
  });

  test('disconnect while the PC checks the PIN cancels it at once', () async {
    final computer = await pc(answers: false);
    final connecting = connect(computer);
    await _eventually(() => computer.gotPin);

    await phone.disconnect();
    // Not after the 4 s an answer may take.
    final result = await connecting.timeout(const Duration(seconds: 1));

    expect(result.cancelled, isTrue);
    expect(phone.connectionState, AppConnectionState.disconnected);
    await _eventually(() => computer.open.isEmpty);
  });

  test('a newer connection replaces the one still opening', () async {
    final slow = Completer<void>();
    final first = await pc(upgradeAfter: slow.future);
    final second = await pc();
    final connecting = connect(first);
    await _eventually(() => first.requests == 1);

    expect((await connect(second)).success, isTrue);
    slow.complete();
    final result = await connecting;
    await _settle();

    expect(result.cancelled, isTrue);
    expect(phone.isConnected, isTrue);
    expect(phone.serverPort, second.port);
    expect(first.gotPin, isFalse);
    expect(first.open, isEmpty);
    expect(second.open, hasLength(1));
  });

  test('disconnect during a reconnect attempt ends the retries', () async {
    final computer = await pc();
    expect((await connect(computer)).success, isTrue);
    final slow = Completer<void>();
    computer.upgradeAfter = slow.future;
    await computer.open.single.close();
    // The first retry comes after 3 s.
    await _eventually(() => computer.requests == 2, seconds: 6);

    await phone.disconnect();
    slow.complete();
    await _settle();

    expect(phone.connectionState, AppConnectionState.disconnected);
    expect(computer.open, isEmpty);
  });
}
