import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// [RawServerSocket.bind]; tests hand in one that fails.
typedef BindSocket = Future<RawServerSocket> Function(dynamic address, int port);

/// A TLS server socket whose handshakes time out, for [HttpServer.listenOn].
///
/// `HttpServer.bindSecure` waits for a client's TLS handshake forever: a
/// client that opens TCP connections and never sends its ClientHello holds a
/// file descriptor each, and enough of them leave the server unable to accept
/// the phone. The pending-auth limits of the server only start once the
/// handshake and the HTTP upgrade request are through. Here each handshake
/// gets [handshakeTimeout], and only [maxPerClient] (per [clientKey]) and
/// [maxTotal] may be under way at once; the rest are closed at once. And
/// each handshake costs the server an RSA signature, so only
/// [maxStartsPerClient] (per [clientKey]) and [maxStartsTotal] may begin
/// within [startWindow]: a client opening and dropping connections in a
/// loop cannot keep the CPU busy. A refused connection is closed before
/// any TLS; nobody is blocked for longer than the window. Phones behind one
/// key (the same IPv6 /64) share its count, and [maxStartsTotal] is for
/// everyone: a few addresses that fill it keep phones from connecting
/// while they go on. The numbers are not measured on a real network.
///
/// dart:io cannot cancel the handshake of a [SecureSocket], so it runs on a
/// [RawSecureSocket] and the result is wrapped in [_RawSocketAdapter].
class TlsHandshakeGate extends Stream<Socket> implements ServerSocket {
  TlsHandshakeGate._(
    this._server,
    this._context, {
    required this.handshakeTimeout,
    required this.maxPerClient,
    required this.maxTotal,
    required this.accepts,
    required this.clientKey,
    required this.maxStartsPerClient,
    required this.maxStartsTotal,
    required this.startWindow,
  }) {
    _subscription = _server.listen(_onConnection, onError: _controller.addError, onDone: _controller.close);
  }

  static Future<TlsHandshakeGate> bind(
    InternetAddress address,
    int port,
    SecurityContext context, {
    Duration handshakeTimeout = const Duration(seconds: 10),
    int maxPerClient = 8,
    int maxTotal = 64,
    bool Function(InternetAddress remote) accepts = _acceptAll,
    required String Function(InternetAddress remote) clientKey,
    // A phone makes one or two a connection (two when it checks the
    // certificate first); reconnecting with backoff stays far below.
    int maxStartsPerClient = 20,
    int maxStartsTotal = 100,
    Duration startWindow = const Duration(seconds: 10),
    @visibleForTesting BindSocket bindSocket = RawServerSocket.bind,
  }) async {
    final server = await bindSocket(address, port);
    return TlsHandshakeGate._(
      server,
      context,
      handshakeTimeout: handshakeTimeout,
      maxPerClient: maxPerClient,
      maxTotal: maxTotal,
      accepts: accepts,
      clientKey: clientKey,
      maxStartsPerClient: maxStartsPerClient,
      maxStartsTotal: maxStartsTotal,
      startWindow: startWindow,
    );
  }

  /// System errors of a PC without IPv6 (the protocol, or any address of it,
  /// is missing): EAFNOSUPPORT and EADDRNOTAVAIL on Linux, their Winsock
  /// counterparts on Windows.
  static const _noIPv6 = {97, 99, 10047, 10049};

  /// [bind] on every address of the PC: IPv6 and IPv4 through one socket,
  /// or IPv4 alone where IPv6 is switched off.
  static Future<TlsHandshakeGate> bindAny(
    int port,
    SecurityContext context, {
    bool Function(InternetAddress remote) accepts = _acceptAll,
    required String Function(InternetAddress remote) clientKey,
    @visibleForTesting BindSocket bindSocket = RawServerSocket.bind,
  }) async {
    Future<TlsHandshakeGate> on(InternetAddress address) =>
        bind(address, port, context, accepts: accepts, clientKey: clientKey, bindSocket: bindSocket);
    try {
      return await on(InternetAddress.anyIPv6);
    } on SocketException catch (e) {
      if (!_noIPv6.contains(e.osError?.errorCode)) rethrow;
      debugPrint('No IPv6 on this computer, listening on IPv4 only ($e)');
      return on(InternetAddress.anyIPv4);
    }
  }

  static bool _acceptAll(InternetAddress _) => true;

  final RawServerSocket _server;
  final SecurityContext _context;
  final Duration handshakeTimeout;
  final int maxPerClient;
  final int maxTotal;

  /// Connections from addresses it refuses are closed before the handshake.
  final bool Function(InternetAddress remote) accepts;

  /// The key handshakes are counted under (see `AuthManager.clientKey`).
  final String Function(InternetAddress remote) clientKey;

  final int maxStartsPerClient;
  final int maxStartsTotal;
  final Duration startWindow;

  final _clock = Stopwatch()..start();

  /// When the handshakes of the last [startWindow] began, per key and in all.
  final Map<String, List<Duration>> _starts = {};
  final List<Duration> _startsTotal = [];

  /// Keys with a handshake counted in the window (at most [maxStartsTotal],
  /// one more until the next sweep).
  @visibleForTesting
  int get trackedClients => _starts.length;

  /// When a refused start was last logged, and how many came since: a
  /// flood must not fill the log files, one line a window tells enough.
  Duration? _refusalLogged;
  int _refusedSince = 0;

  void _logRefusal(String key) {
    final now = _clock.elapsed;
    final last = _refusalLogged;
    if (last != null && now - last < startWindow) {
      _refusedSince++;
      return;
    }
    final more = _refusedSince > 0 ? ' ($_refusedSince more refused since the last line)' : '';
    debugPrint('Refused connection from $key: too many new connections$more');
    _refusalLogged = now;
    _refusedSince = 0;
  }

  /// Whether a handshake from [key] may begin now; counts it when it may.
  bool _mayStart(String key) {
    final now = _clock.elapsed;
    final since = now - startWindow;
    _startsTotal.removeWhere((t) => t <= since);
    final mine = _starts[key];
    mine?.removeWhere((t) => t <= since);
    if (mine != null && mine.isEmpty) _starts.remove(key);
    if ((mine?.length ?? 0) >= maxStartsPerClient || _startsTotal.length >= maxStartsTotal) return false;
    // Old keys go once their window has passed; bounded by maxStartsTotal.
    if (_starts.length > maxStartsTotal) {
      _starts.removeWhere((_, times) => times.every((t) => t <= since));
    }
    _starts.putIfAbsent(key, () => []).add(now);
    _startsTotal.add(now);
    return true;
  }

  final _controller = StreamController<Socket>();
  late final StreamSubscription<RawSocket> _subscription;
  final Map<String, int> _handshaking = {};
  int _handshakingTotal = 0;

  @visibleForTesting
  int get handshakesInProgress => _handshakingTotal;

  void _onConnection(RawSocket raw) {
    final InternetAddress remote;
    try {
      remote = raw.remoteAddress;
    } catch (_) {
      raw.close();
      return;
    }
    if (!accepts(remote)) {
      debugPrint('Refused connection from ${remote.address}: not on the local network');
      raw.close();
      return;
    }
    final key = clientKey(remote);
    final current = _handshaking[key] ?? 0;
    if (current >= maxPerClient || _handshakingTotal >= maxTotal) {
      debugPrint('Refused connection from $key: too many TLS handshakes under way');
      raw.close();
      return;
    }
    if (!_mayStart(key)) {
      _logRefusal(key);
      raw.close();
      return;
    }
    _handshaking[key] = current + 1;
    _handshakingTotal++;

    RawSecureSocket.secureServer(raw, _context).timeout(handshakeTimeout).then(
      (secure) {
        if (_controller.isClosed) {
          secure.close();
        } else {
          _controller.add(_RawSocketAdapter(secure));
        }
      },
      onError: (Object e) {
        // A timed-out handshake still holds the socket: closing it ends the
        // handshake (whose late error the timeout swallows).
        debugPrint('TLS handshake with $key failed: $e');
        raw.close();
      },
    ).whenComplete(() {
      final left = (_handshaking[key] ?? 1) - 1;
      if (left <= 0) {
        _handshaking.remove(key);
      } else {
        _handshaking[key] = left;
      }
      _handshakingTotal--;
    });
  }

  @override
  StreamSubscription<Socket> listen(
    void Function(Socket event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      _controller.stream.listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);

  @override
  int get port => _server.port;

  @override
  InternetAddress get address => _server.address;

  @override
  Future<ServerSocket> close() async {
    await _server.close();
    await _subscription.cancel();
    // Not awaited: its future waits for a listener that may never come (or
    // that HttpServer.close already cancelled) to take the done event.
    unawaited(_controller.close());
    return this;
  }
}

/// A [Socket] over a connected [RawSecureSocket], with the read and write
/// handling dart:io's own socket has: one read per read event, writes
/// buffered until the socket takes them, and the send side shut down (TLS
/// close_notify) once everything is written after [close].
class _RawSocketAdapter extends Stream<Uint8List> implements Socket {
  _RawSocketAdapter(this._raw) {
    _controller = StreamController<Uint8List>(
      sync: true,
      onPause: () => _raw.readEventsEnabled = false,
      onResume: () => _raw.readEventsEnabled = true,
      onCancel: () {
        // The reader stopped listening: nothing more is wanted from the peer.
        if (!_readClosed) {
          _readClosed = true;
          _closeIfDone();
        }
      },
    );
    _raw.listen(_onEvent, onError: _onError, cancelOnError: true);
  }

  final RawSecureSocket _raw;
  late final StreamController<Uint8List> _controller;
  final _done = Completer<void>();

  final List<List<int>> _pending = [];
  int _offset = 0;
  final List<Completer<void>> _flushWaiters = [];
  bool _closing = false;
  bool _writeShutdown = false;
  bool _readClosed = false;
  bool _destroyed = false;

  @override
  Encoding encoding = utf8;

  void _onEvent(RawSocketEvent event) {
    switch (event) {
      case RawSocketEvent.read:
        if (_destroyed) return;
        final data = _raw.read();
        if (data != null && !_controller.isClosed) _controller.add(data);
      case RawSocketEvent.write:
        _flushWrites();
      case RawSocketEvent.readClosed:
        _readClosed = true;
        if (!_controller.isClosed) _controller.close();
        _closeIfDone();
      case RawSocketEvent.closed:
        _finish();
    }
  }

  void _onError(Object error, [StackTrace? stackTrace]) {
    if (!_controller.isClosed) {
      _controller.addError(error, stackTrace);
      _controller.close();
    }
    _finish(error, stackTrace);
  }

  /// Both directions are done: release the socket.
  void _closeIfDone() {
    if (_readClosed && _writeShutdown) _finish();
  }

  void _finish([Object? error, StackTrace? stackTrace]) {
    if (!_destroyed) {
      _destroyed = true;
      try {
        _raw.close();
      } catch (_) {}
    }
    if (!_controller.isClosed) _controller.close();
    _pending.clear();
    for (final waiter in _flushWaiters) {
      if (!waiter.isCompleted) waiter.complete();
    }
    _flushWaiters.clear();
    if (!_done.isCompleted) {
      if (error != null) {
        _done.completeError(error, stackTrace);
      } else {
        _done.complete();
      }
    }
  }

  void _flushWrites() {
    if (_destroyed) return;
    try {
      while (_pending.isNotEmpty) {
        final chunk = _pending.first;
        _offset += _raw.write(chunk, _offset);
        if (_offset < chunk.length) {
          _raw.writeEventsEnabled = true;
          return;
        }
        _pending.removeAt(0);
        _offset = 0;
      }
    } catch (e, st) {
      _onError(e, st);
      return;
    }
    for (final waiter in _flushWaiters) {
      waiter.complete();
    }
    _flushWaiters.clear();
    if (_closing && !_writeShutdown) {
      _writeShutdown = true;
      try {
        _raw.shutdown(SocketDirection.send);
      } catch (_) {}
      if (!_done.isCompleted) _done.complete();
      _closeIfDone();
    }
  }

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      _controller.stream.listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);

  @override
  void add(List<int> data) {
    if (_closing) throw StateError('StreamSink is closed');
    if (_destroyed || data.isEmpty) return;
    _pending.add(data);
    _flushWrites();
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) => _finish(error, stackTrace);

  @override
  Future addStream(Stream<List<int>> stream) {
    final completer = Completer<void>();
    stream.listen(
      add,
      onError: (Object e, StackTrace st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );
    return completer.future;
  }

  @override
  Future flush() {
    if (_pending.isEmpty || _destroyed) return Future.value();
    final waiter = Completer<void>();
    _flushWaiters.add(waiter);
    return waiter.future;
  }

  @override
  Future close() {
    if (!_closing) {
      _closing = true;
      _flushWrites();
    }
    return _done.future;
  }

  @override
  Future get done => _done.future;

  @override
  void destroy() => _finish();

  @override
  void write(Object? object) => add(encoding.encode('$object'));

  @override
  void writeAll(Iterable objects, [String separator = '']) => write(objects.join(separator));

  @override
  void writeln([Object? object = '']) => write('$object\n');

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));

  @override
  bool setOption(SocketOption option, bool enabled) => _raw.setOption(option, enabled);

  @override
  Uint8List getRawOption(RawSocketOption option) => _raw.getRawOption(option);

  @override
  void setRawOption(RawSocketOption option) => _raw.setRawOption(option);

  @override
  int get port => _raw.port;

  @override
  int get remotePort => _raw.remotePort;

  @override
  InternetAddress get address => _raw.address;

  @override
  InternetAddress get remoteAddress => _raw.remoteAddress;
}
