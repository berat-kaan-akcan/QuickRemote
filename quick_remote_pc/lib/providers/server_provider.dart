import 'package:flutter/material.dart';
import '../services/server/network_manager.dart';
import '../services/websocket_server.dart';

/// Provider wrapper for WebSocketServer so it can notify listeners.
class WebSocketServerProvider extends ChangeNotifier {
  final WebSocketServer server = WebSocketServer();
  String _localIP = '...';
  bool _isRunning = false;
  bool _isStarting = false;
  int _clientCount = 0;
  String _lastCommand = '';
  bool _laserActive = false;
  String _pin = '';
  NetworkTrust _networkTrust = NetworkTrust.unknown;
  Object? _startError;
  bool _mdnsAvailable = true;
  String? _certFingerprint;

  String get localIP => _localIP;
  bool get isRunning => _isRunning;
  bool get isStarting => _isStarting;
  int get clientCount => _clientCount;
  String get lastCommand => _lastCommand;
  int get port => server.port;
  bool get laserActive => _laserActive;
  String get pin => _pin;
  NetworkTrust get networkTrust => _networkTrust;
  bool get publicNetwork => _networkTrust == NetworkTrust.untrusted;
  Object? get startError => _startError;
  bool get mdnsAvailable => _mdnsAvailable;
  String? get certFingerprint => _certFingerprint;

  /// How long new pairing is paused after too many wrong PINs; null while it is not.
  Duration? get pairingPause => server.pairingPause.value;
  bool get pairedOnce => server.pairedOnce.value;
  List<ConnectedClient> get connectedClients => server.connectedClients.value;

  WebSocketServerProvider() {
    server.isRunning.addListener(_onRunningChanged);
    server.clientCount.addListener(_onClientCountChanged);
    server.lastCommand.addListener(_onLastCommandChanged);
    server.laserActive.addListener(_onLaserChanged);
    server.pin.addListener(_onPinChanged);
    server.networkTrust.addListener(_onNetworkTrustChanged);
    server.localIP.addListener(_onLocalIPChanged);
    server.startError.addListener(_onStartErrorChanged);
    server.mdnsAvailable.addListener(_onMdnsChanged);
    server.certFingerprint.addListener(_onCertFingerprintChanged);
    server.pairingPause.addListener(notifyListeners);
    server.pairedOnce.addListener(notifyListeners);
    server.connectedClients.addListener(notifyListeners);
    _init();
  }

  Future<void> _init() async {
    _localIP = await server.getLocalIP();
    notifyListeners();
  }

  void _onLocalIPChanged() {
    _localIP = server.localIP.value;
    notifyListeners();
  }

  void _onRunningChanged() {
    _isRunning = server.isRunning.value;
    notifyListeners();
  }

  void _onClientCountChanged() {
    _clientCount = server.clientCount.value;
    notifyListeners();
  }

  void _onLastCommandChanged() {
    _lastCommand = server.lastCommand.value;
    notifyListeners();
  }

  void _onLaserChanged() {
    _laserActive = server.laserActive.value;
    notifyListeners();
  }

  void _onPinChanged() {
    _pin = server.pin.value;
    notifyListeners();
  }

  void _onNetworkTrustChanged() {
    _networkTrust = server.networkTrust.value;
    notifyListeners();
  }

  void _onStartErrorChanged() {
    _startError = server.startError.value;
    notifyListeners();
  }

  void _onMdnsChanged() {
    _mdnsAvailable = server.mdnsAvailable.value;
    notifyListeners();
  }

  void _onCertFingerprintChanged() {
    _certFingerprint = server.certFingerprint.value;
    notifyListeners();
  }

  Future<void> startServer() async {
    _isStarting = true;
    notifyListeners();
    final futures = await Future.wait([
      server.start(),
      server.getLocalIP(),
    ]);
    _localIP = futures[1] as String;
    _isStarting = false;
    notifyListeners();
  }

  Future<void> stopServer() async {
    await server.stop();
    notifyListeners();
  }

  void triggerSlideStateUpdate() {
    server.triggerSlideStateUpdate();
  }

  @override
  void dispose() {
    server.isRunning.removeListener(_onRunningChanged);
    server.clientCount.removeListener(_onClientCountChanged);
    server.lastCommand.removeListener(_onLastCommandChanged);
    server.laserActive.removeListener(_onLaserChanged);
    server.pin.removeListener(_onPinChanged);
    server.networkTrust.removeListener(_onNetworkTrustChanged);
    server.localIP.removeListener(_onLocalIPChanged);
    server.startError.removeListener(_onStartErrorChanged);
    server.mdnsAvailable.removeListener(_onMdnsChanged);
    server.certFingerprint.removeListener(_onCertFingerprintChanged);
    server.pairingPause.removeListener(notifyListeners);
    server.pairedOnce.removeListener(notifyListeners);
    server.connectedClients.removeListener(notifyListeners);
    server.stop();
    super.dispose();
  }
}
