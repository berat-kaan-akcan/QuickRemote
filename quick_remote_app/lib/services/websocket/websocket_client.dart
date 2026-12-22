import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import 'package:crypto/crypto.dart';
import 'package:quick_remote_shared/quick_remote_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../device_name.dart';
import '../websocket_service.dart' show AppConnectionState, ConnectionError, ConnectionResult;
import 'failure.dart';

class WebSocketClient {
  WebSocketChannel? _channel;
  StreamSubscription? _streamSubscription;
  AppConnectionState _connectionState = AppConnectionState.disconnected;
  String _serverAddress = '';
  Timer? _reconnectTimer;

  // Reconnect state
  String? _lastHost;
  int? _lastPort;
  String? _lastPin;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 10;
  static const Duration _reconnectDelay = Duration(seconds: 3);

  /// Counts the attempts. A newer [connect] or a [disconnect] makes the one
  /// before it stale: it opens nothing any more and changes no state.
  int _attempt = 0;

  /// Ends the wait of the attempt under way, so that it returns at once.
  void Function()? _abandon;

  // Callbacks
  final void Function(AppConnectionState) onConnectionStateChanged;
  final void Function(Map<String, dynamic>) onMessage;
  /// A slide picture; the PC sends them only after SLIDE_PREVIEW:1.
  final void Function(SlideImageFrame) onImage;
  final void Function(ConnectionFailure?) onAuthResolved;

  WebSocketClient({
    required this.onConnectionStateChanged,
    required this.onMessage,
    required this.onImage,
    required this.onAuthResolved,
  });

  /// Close code of a phone removed on the PC (`WebSocketServer.closedByPc`).
  static const closedByPc = 4005;

  bool get isConnected => _connectionState == AppConnectionState.connected;
  AppConnectionState get connectionState => _connectionState;
  String get serverAddress => _serverAddress;

  /// The PC of the last attempt; null before the first.
  String? get host => _lastHost;
  int? get port => _lastPort;

  void _setState(AppConnectionState state) {
    if (_connectionState != state) {
      _connectionState = state;
      onConnectionStateChanged(_connectionState);
    }
  }

  /// Makes the attempt under way stale and returns the new one's number.
  int _supersede() {
    _abandon?.call();
    _abandon = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    return ++_attempt;
  }

  /// Takes the socket out before the first wait: a newer attempt may set its
  /// own meanwhile.
  Future<void> _closeChannel() async {
    final subscription = _streamSubscription;
    final channel = _channel;
    _streamSubscription = null;
    _channel = null;
    await subscription?.cancel();
    await channel?.sink.close();
  }

  Future<ConnectionResult> connect(String host, int port, {String? pin, String? expectedFingerprint}) async {
    if (pin == null || pin.isEmpty) {
      return const ConnectionResult(
        success: false,
        error: ConnectionError.pinEmpty,
      );
    }

    final attempt = _supersede();
    bool stale() => attempt != _attempt;
    await _closeChannel();
    if (stale()) return const ConnectionResult.cancelled();

    _setState(_reconnectAttempts > 0
        ? AppConnectionState.reconnecting
        : AppConnectionState.connecting);

    _serverAddress = '$host:$port';
    _lastHost = host;
    _lastPort = port;
    _lastPin = pin;

    try {
      String formattedHost = host;
      if (host.contains(':') && !host.startsWith('[')) {
        formattedHost = '[$host]';
      }
      final uri = Uri.parse('wss://$formattedHost:$port');
      final prefs = await SharedPreferences.getInstance();
      if (stale()) return const ConnectionResult.cancelled();
      final key = 'cert_fingerprint_$host';
      // A fingerprint from the QR code comes straight from the PC screen, so it
      // takes precedence over whatever was pinned for this address before.
      final qrPinned = expectedFingerprint != null;
      final pinnedFingerprint = expectedFingerprint ?? prefs.getString(key);
      bool isCertMismatch = false;
      bool isUnverified = false;
      String? seenFingerprint;

      // No trusted roots: every certificate reaches the callback, so the pin is
      // enforced even for a certificate that a public CA would vouch for.
      final httpClient = HttpClient(context: SecurityContext(withTrustedRoots: false));
      httpClient.badCertificateCallback = (X509Certificate cert, String callbackHost, int callbackPort) {
        final actualFingerprint = sha256.convert(cert.der).toString();
        seenFingerprint = actualFingerprint;
        if (pinnedFingerprint == actualFingerprint) return true;
        // Nothing to check against: stop before the PIN goes out, so a fake
        // PC answering the mDNS query or the typed address never sees it.
        if (pinnedFingerprint == null) {
          isUnverified = true;
        } else {
          isCertMismatch = true;
        }
        return false;
      };

      WebSocket ws;
      _abandon = () => httpClient.close(force: true);
      try {
        ws = await WebSocket.connect(uri.toString(), customClient: httpClient).timeout(
          const Duration(seconds: 5),
          onTimeout: () => throw const SocketException('Connection timed out'),
        );
        ws.pingInterval = const Duration(seconds: 30);
      } catch (e) {
        // Also ends an opening that only ran out of time here.
        httpClient.close(force: true);
        if (stale()) return const ConnectionResult.cancelled();
        if (e is WebSocketException && e.httpStatusCode == HttpStatus.tooManyRequests) {
          _setState(AppConnectionState.disconnected);
          return const ConnectionResult(success: false, error: ConnectionError.rateLimited);
        }
        if (e is! HandshakeException) rethrow;
        if (isUnverified) {
          _setState(AppConnectionState.disconnected);
          return ConnectionResult(
            success: false,
            error: ConnectionError.unverified,
            newFingerprint: seenFingerprint,
            mismatchHost: host,
          );
        }
        if (isCertMismatch) {
          _setState(AppConnectionState.certMismatch);
          if (qrPinned) {
            return ConnectionResult(
              success: false,
              error: ConnectionError.certRejected,
              mismatchHost: host,
            );
          }
          return ConnectionResult(
            success: false,
            error: ConnectionError.certMismatch,
            newFingerprint: seenFingerprint,
            mismatchHost: host,
          );
        }
        rethrow;
      }

      final name = await DeviceName.get();
      if (stale()) {
        // The PIN stays here.
        unawaited(ws.close());
        return const ConnectionResult.cancelled();
      }

      final channel = IOWebSocketChannel(ws);
      _channel = channel;
      final authCompleter = Completer<ConnectionResult>();
      bool authResolved = false;
      _abandon = () {
        if (!authCompleter.isCompleted) authCompleter.complete(const ConnectionResult.cancelled());
      };

      // Older PCs read only "auth" and ignore the name.
      channel.sink.add(jsonEncode({'auth': pin, 'name': ?name}));

      _streamSubscription = channel.stream.listen(
        (data) {
          if (stale()) return;
          try {
            if (data is List<int>) {
              final frame = SlideImageFrame.decode(data);
              if (frame != null && authResolved) onImage(frame);
              return;
            }
            final message = jsonDecode(data as String);
            if (message['type'] == 'auth') {
              if (message['status'] == 'fail') {
                final rateLimited = message['reason'] == 'rate_limited';
                debugPrint(rateLimited ? 'Auth refused: rate limited' : 'Auth failed: wrong PIN');
                _setState(AppConnectionState.disconnected);
                channel.sink.close();
                if (!authResolved) {
                  authResolved = true;
                  final error = rateLimited ? ConnectionError.rateLimited : ConnectionError.wrongPin;
                  onAuthResolved(ConnectionFailure(error));
                  authCompleter.complete(ConnectionResult(success: false, error: error));
                }
                return;
              }
              debugPrint('Auth successful');
              // Trust on first use only after the PIN was accepted, so a failed
              // attempt against an impostor never pins the impostor's certificate.
              final fingerprint = seenFingerprint;
              if (fingerprint != null && prefs.getString(key) != fingerprint) {
                prefs.setString(key, fingerprint);
              }
              onMessage(message); // carries the PC's presenter/platform info
              _reconnectAttempts = 0;
              _setState(AppConnectionState.connected);
              if (!authResolved) {
                authResolved = true;
                onAuthResolved(null); // Success
                authCompleter.complete(const ConnectionResult.ok());
              }
              return;
            }

            onMessage(message);
          } catch (e) {
            debugPrint('Parse error: $e');
          }
        },
        onDone: () {
          if (stale()) return;
          final wasConnected = isConnected;
          debugPrint('WebSocket disconnected');
          if (ws.closeCode == closedByPc) {
            // The user removed this phone on the PC; the PIN changed too.
            _reconnectTimer?.cancel();
            onAuthResolved(const ConnectionFailure(ConnectionError.closedByPc));
            _setState(AppConnectionState.failed);
            return;
          }
          if (!authResolved) {
            authResolved = true;
            onAuthResolved(const ConnectionFailure(ConnectionError.closed));
            authCompleter.complete(const ConnectionResult(success: false, error: ConnectionError.closed));
          }
          if (wasConnected) {
            _scheduleReconnect();
          } else {
            _setState(AppConnectionState.disconnected);
          }
        },
        onError: (error) {
          if (stale()) return;
          final wasConnected = isConnected;
          debugPrint('WebSocket error: $error');
          if (!authResolved) {
            authResolved = true;
            onAuthResolved(ConnectionFailure(ConnectionError.unknown, '$error'));
            authCompleter.complete(
              ConnectionResult(success: false, error: ConnectionError.unknown, detail: '$error'),
            );
          }
          if (wasConnected) {
            _scheduleReconnect();
          } else {
            _setState(AppConnectionState.disconnected);
          }
        },
      );

      if (authResolved) {
        return const ConnectionResult.ok();
      }

      return await authCompleter.future.timeout(
        const Duration(seconds: 4),
        onTimeout: () {
          debugPrint('Auth response timeout');
          _setState(AppConnectionState.disconnected);
          channel.sink.close();
          return const ConnectionResult(success: false, error: ConnectionError.authTimeout);
        },
      );
    } on SocketException catch (e) {
      debugPrint('Connection failed (socket): $e');
      _setState(AppConnectionState.disconnected);
      return ConnectionResult(
        success: false,
        error: ConnectionError.serverNotFound,
        detail: e.message,
      );
    } on TimeoutException catch (_) {
      debugPrint('Connection failed (timeout)');
      _setState(AppConnectionState.disconnected);
      return const ConnectionResult(success: false, error: ConnectionError.timeout);
    } catch (e) {
      debugPrint('Connection failed: $e');
      _setState(AppConnectionState.disconnected);
      return ConnectionResult(
        success: false,
        error: ConnectionError.unknown,
        detail: '$e',
      );
    }
  }

  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      debugPrint('Max reconnect attempts reached');
      _setState(AppConnectionState.failed);
      return;
    }
    if (_lastHost == null || _lastPort == null) return;

    _reconnectTimer?.cancel();
    _reconnectAttempts++;
    debugPrint(
      'Scheduling reconnect attempt $_reconnectAttempts/$_maxReconnectAttempts',
    );

    _setState(AppConnectionState.reconnecting);

    _reconnectTimer = Timer(_reconnectDelay, () async {
      if (isConnected) return;
      debugPrint('Attempting reconnect...');
      final result = await connect(_lastHost!, _lastPort!, pin: _lastPin);
      if (!result.success && !result.cancelled && !isConnected) {
        if (result.error == ConnectionError.pinEmpty ||
            result.error == ConnectionError.wrongPin ||
            result.error == ConnectionError.certMismatch ||
            result.error == ConnectionError.unverified ||
            result.error == ConnectionError.certRejected) {
          debugPrint('Fatal error (${result.error}), stopping reconnect loop');
          _setState(AppConnectionState.failed);
          return;
        }
        _scheduleReconnect();
      }
    });
  }

  void sendCommand(String command) {
    if (isConnected && _channel != null) {
      try {
        _channel!.sink.add(jsonEncode({'command': command}));
        debugPrint('Sent: $command');
      } catch (e) {
        debugPrint('Failed to send command: $e');
      }
    }
  }

  void sendTouchOrLaser(String type, double dx, double dy) =>
      sendMove(MoveFrame(type == 'TOUCH' ? MoveFrame.touch : MoveFrame.laser, dx, dy));

  void sendMove(MoveFrame frame) {
    if (isConnected && _channel != null) {
      try {
        _channel!.sink.add(frame.encode());
      } catch (e) {
        debugPrint('Failed to send binary data: $e');
      }
    }
  }

  /// A connection the user starts gets the full set of reconnect attempts
  /// again; [disconnect] used them up so the closing socket does not retry.
  void resetReconnectAttempts() => _reconnectAttempts = 0;

  Future<void> disconnect() async {
    _supersede();
    _reconnectAttempts = _maxReconnectAttempts;
    _lastHost = null;
    _lastPort = null;
    _lastPin = null;
    // Before the wait: a new connection may start during it.
    final closing = _closeChannel();
    _setState(AppConnectionState.disconnected);
    await closing;
  }

  void manualReconnect() {
    if (_lastHost != null && _lastPort != null) {
      _reconnectAttempts = 0;
      connect(_lastHost!, _lastPort!, pin: _lastPin);
    }
  }

  Future<ConnectionResult> acceptCertificateAndReconnect(
    String host,
    String newFingerprint, {
    required int port,
    String? pin,
  }) {
    // Pin the approved certificate for this attempt only. The success path in
    // connect() stores it once the PIN is accepted, so a wrong PIN against an
    // impostor never makes the impostor's certificate permanent.
    return connect(host, port, pin: pin, expectedFingerprint: newFingerprint);
  }
}
