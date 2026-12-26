import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_remote_app/services/bluetooth/bt_hid_service.dart';
import 'package:quick_remote_app/services/bluetooth/bt_key_mapping.dart';
import 'package:quick_remote_app/services/discovery_service.dart';
import 'package:quick_remote_app/services/presentation_timer_controller.dart';
import 'package:quick_remote_app/services/wear/wear_bridge.dart';
import 'package:quick_remote_app/services/websocket_service.dart';
import 'package:quick_remote_app/theme/app_color_theme.dart';
import 'package:quick_remote_shared/quick_remote_shared.dart';

/// The connection as the bridge sees it, with what it sent kept in [sent].
class FakeConnection extends WebSocketService {
  AppConnectionState state = AppConnectionState.disconnected;
  String address = '';
  bool running = false;
  bool overlay = false;
  String? front;
  PresenterCaps? caps;
  int current = 0;
  int total = 0;
  Failure? error;
  String? name;
  String showProgram = 'powerpoint';
  String? platform;
  final sent = <Object>[];

  @override
  bool get isConnected => state == AppConnectionState.connected;
  @override
  AppConnectionState get connectionState => state;
  @override
  String get serverAddress => address;
  @override
  String? get pcName => name;
  @override
  String get presenter => showProgram;
  @override
  String? get pcPlatform => platform;
  @override
  bool get isPptRunning => running;
  @override
  bool get toolsAnywhere => overlay;
  @override
  String? get frontWindow => front;
  @override
  PresenterCaps? get presenterCaps => caps;
  @override
  int get currentSlide => current;
  @override
  int get totalSlides => total;
  @override
  Failure? get lastCommandError => error;

  @override
  void sendCommand(String command) => sent.add(command);
  @override
  void sendTouchOrLaser(String type, double dx, double dy) => sent.add((type, dx, dy));

  void connect192() {
    state = AppConnectionState.connected;
    address = '192.168.1.20:8765';
    notifyListeners();
  }

  void change() => notifyListeners();
}

class FakeDiscovery extends DiscoveryService {
  final found = <DiscoveredDevice>[];

  @override
  List<DiscoveredDevice> get devices => found;
}

/// The Bluetooth keyboard, with the reports it was asked to send in [sent].
class FakeKeyboard implements BtHidService {
  final _states = StreamController<BtHidConnectionState>.broadcast(sync: true);
  BtHidConnectionState state = BtHidConnectionState.disconnected;
  String? computer;
  String? target;
  final sent = <Object>[];

  void set(BtHidConnectionState next, {String? computer, String? target}) {
    state = next;
    this.computer = computer;
    this.target = target;
    _states.add(next);
  }

  @override
  final siteShow = BtSiteShow();
  @override
  Stream<BtHidConnectionState> get stateStream => _states.stream;
  @override
  BtHidConnectionState get connectionState => state;
  @override
  bool get isConnected => state == BtHidConnectionState.connected;
  @override
  String? get connectedDeviceName => computer;
  @override
  String? get targetName => target;

  @override
  Future<void> sendKeyCombo(List<int> modifiers, int keyCode) async =>
      sent.add((modifiers.fold(0, (all, m) => all | m), keyCode));
  @override
  Future<void> sendMouseMove(int dx, int dy, {int buttons = 0}) async => sent.add(('mouse', dx, dy));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The talk's clock in the state while none runs.
const noClock = {'duration': 0, 'timerTarget': 0, 'timerRunning': false, 'timerStart': 0, 'timerElapsed': 0};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.quickremote.quick_remote_app/wear');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late FakeConnection ws;
  late FakeDiscovery discovery;
  late FakeKeyboard keyboard;
  late BtTarget program;
  late ValueNotifier<int> picked;
  late int length;
  late TimerAlerts alerts;
  late WearBridge bridge;
  late List<MethodCall> toWatch;
  late DateTime clock;
  late int nearbyAsked;
  late bool nearbyGranted;
  late String? watchTheme;

  /// A message from the watch, as the native WearRelay hands it over.
  Future<void> fromWatch(String method, [Object? arguments]) async {
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
  }

  List<Map<Object?, Object?>> states() =>
      [for (final call in toWatch) if (call.method == 'state') call.arguments as Map<Object?, Object?>];

  setUp(() {
    toWatch = [];
    nearbyAsked = 0;
    nearbyGranted = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      toWatch.add(call);
      return null;
    });
    ws = FakeConnection();
    discovery = FakeDiscovery();
    clock = DateTime(2026, 10, 13, 9);
    keyboard = FakeKeyboard();
    program = BtTarget.powerpoint;
    picked = ValueNotifier(0);
    length = 0;
    watchTheme = null;
    alerts = const TimerAlerts(warnings: {300: 'double', 60: 'long'}, timeUp: 'triple');
    bridge = WearBridge(
      ws,
      discovery,
      bt: keyboard,
      btTarget: () => program,
      talkDuration: () => length,
      setTalkDuration: (seconds) {
        length = seconds;
        picked.value++;
      },
      timerAlerts: () => alerts,
      watchTheme: () => watchTheme,
      settings: picked,
      now: () => clock,
      askNearbyDevices: () async {
        nearbyAsked++;
        return nearbyGranted;
      },
    );
    WearBridge.failureText = (failure) => 'text for ${(failure as RemoteFailure).error?.code}';
  });

  tearDown(() {
    bridge.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('nothing is written until a watch asks', () async {
    ws.connect192();
    expect(toWatch, isEmpty);

    await fromWatch('hello');
    expect(states(), [
      {'link': 'connected', 'mode': 'wifi', 'pc': '192.168.1.20', 'running': false, 'laserAnywhere': false, 'blankAnywhere': false, 'viewer': false, 'current': 0, 'total': 0, 'pointer': 'laser', ...noClock},
    ]);
  });

  test('a watch gets its laser socket: the permission is asked once, then it listens', () async {
    nearbyGranted = true;
    await fromWatch('hello');
    await fromWatch('hello');
    await pumpEventQueue();
    expect(nearbyAsked, 1);
    expect(toWatch.where((call) => call.method == 'startDirect'), hasLength(1));
  });

  test('without the permission the socket does not listen', () async {
    await fromWatch('hello');
    await pumpEventQueue();
    expect(nearbyAsked, 1);
    expect(toWatch.where((call) => call.method == 'startDirect'), isEmpty);
  });

  test('every hello is answered, a change is written once', () async {
    await fromWatch('hello');
    await fromWatch('hello');
    expect(states().map((s) => s['link']), ['disconnected', 'disconnected']);

    ws.connect192();
    ws.change();
    expect(states().length, 3);

    ws
      ..running = true
      ..current = 5
      ..total = 20
      ..change();
    expect(states().last, {
      'link': 'connected',
      'mode': 'wifi',
      'pc': '192.168.1.20',
      'running': true,
      'laserAnywhere': false,
      'blankAnywhere': false,
      'viewer': false,
      'current': 5,
      'total': 20,
      'pointer': 'laser',
      // The show started: the talk's clock counts up from now.
      'duration': 0,
      'timerTarget': 0,
      'timerRunning': true,
      'timerStart': clock.millisecondsSinceEpoch,
      'timerElapsed': 0,
    });
  });

  test('a PC whose overlay draws the laser tells the watch it works without a show', () async {
    await fromWatch('hello');
    ws
      ..connect192()
      ..overlay = true
      ..change();
    expect(states().last['laserAnywhere'], isTrue);
  });

  test('black and white work without a show where the PC says so', () async {
    await fromWatch('hello');
    ws
      ..connect192()
      ..overlay = true
      ..caps = const PresenterCaps(front: FrontWindow.pdf, caps: {RemoteCaps.blank})
      ..change();
    expect(states().last['blankAnywhere'], isTrue);
    ws
      ..caps = const PresenterCaps(front: FrontWindow.pdf)
      ..change();
    expect(states().last['blankAnywhere'], isFalse);
  });

  test('a PDF viewer or browser in front without a show makes Start full screen on the watch', () async {
    await fromWatch('hello');
    ws
      ..connect192()
      ..front = FrontWindow.browser
      ..change();
    expect(states().last['viewer'], isTrue);

    // A show in front of it, or another window: Start is Start again.
    ws
      ..running = true
      ..change();
    expect(states().last['viewer'], isFalse);
    ws
      ..running = false
      ..front = FrontWindow.editor
      ..change();
    expect(states().last['viewer'], isFalse);
  });

  group('the color theme', () {
    test('goes to the watch while the switch is on, and again when it changes', () async {
      watchTheme = 'mint';
      await fromWatch('hello');
      expect(states().last['theme'], 'mint');

      watchTheme = 'violet';
      picked.value++;
      expect(states().last['theme'], 'violet');
      expect(states(), hasLength(2));
    });

    test('is left out while the switch is off: the watch keeps its own', () async {
      watchTheme = 'oled';
      await fromWatch('hello');
      watchTheme = null;
      picked.value++;
      expect(states(), hasLength(2));
      expect(states().last.containsKey('theme'), isFalse);
    });

    test('a watch is always dark: light-only Sunset is sent as Cobalt', () {
      expect(WearBridge.watchThemeOf(AppColorTheme.sunset), 'cobalt');
      expect(WearBridge.watchThemeOf(AppColorTheme.cobalt), 'cobalt');
      expect(WearBridge.watchThemeOf(AppColorTheme.highContrast), 'contrast');
      expect(
        {for (final theme in AppColorTheme.values) WearBridge.watchThemeOf(theme)},
        {'cobalt', 'oled', 'contrast', 'mint', 'violet'},
      );
    });
  });

  test('connecting and reconnecting are told apart from no connection', () async {
    await fromWatch('hello');
    for (final state in [AppConnectionState.connecting, AppConnectionState.reconnecting]) {
      ws
        ..state = state
        ..change();
      expect(states().last['link'], 'connecting');
    }
    ws
      ..state = AppConnectionState.failed
      ..change();
    expect(states().last['link'], 'disconnected');
  });

  test('an older PC is named as mDNS found it, and keeps the name when the search starts over', () async {
    discovery.found.add(DiscoveredDevice(name: 'Ofis-PC', ip: '192.168.1.20', port: 8765));
    ws.connect192();
    await fromWatch('hello');
    expect(states().last['pc'], 'Ofis-PC');

    discovery.found.clear();
    await fromWatch('hello');
    expect(states().last['pc'], 'Ofis-PC');
  });

  test('the name the PC gives comes before the mDNS name', () async {
    discovery.found.add(DiscoveredDevice(name: 'Ofis-PC', ip: '192.168.1.20', port: 8765));
    ws
      ..name = 'berat-cachyos'
      ..connect192();
    await fromWatch('hello');
    expect(states().last['pc'], 'berat-cachyos');
  });

  test('Windows WPS has a laser too', () async {
    await fromWatch('hello');
    ws
      ..platform = 'windows'
      ..showProgram = 'wps'
      ..connect192();
    expect(states().last['pointer'], 'laser');
  });

  test('a watch command is sent as the phone would send it', () async {
    ws.connect192();
    await fromWatch('command', RemoteCommands.next);
    await fromWatch('command', RemoteCommands.blackScreen);
    expect(ws.sent, [RemoteCommands.next, RemoteCommands.blackScreen]);
  });

  test('commands the watch has no button for are dropped', () async {
    ws.connect192();
    await fromWatch('command', RemoteCommands.lock);
    await fromWatch('command', RemoteCommands.startAt(3));
    await fromWatch('command', 42);
    expect(ws.sent, isEmpty);
  });

  test('nothing is sent without a PC', () async {
    await fromWatch('command', RemoteCommands.next);
    await fromWatch('move', [4.0, 2.0]);
    expect(ws.sent, isEmpty);
  });

  test('laser movement goes out as LASER frames within the PC\'s limit', () async {
    ws.connect192();
    await fromWatch('command', RemoteCommands.modeLaser);
    await fromWatch('move', [1200.0, -30.0]);
    expect(ws.sent, [
      RemoteCommands.modeLaser,
      ('LASER', 500.0, -30.0),
      ('LASER', 500.0, 0.0),
      ('LASER', 200.0, 0.0),
    ]);
  });

  test('a MODE_LASER after the first movement does not toggle the laser off', () async {
    ws.connect192();
    // The movement came over the watch's socket, the command over the Data Layer.
    await fromWatch('move', [3.0, 4.0]);
    await fromWatch('command', RemoteCommands.modeLaser);
    expect(ws.sent, [RemoteCommands.modeLaser, ('LASER', 3.0, 4.0)]);
  });

  // testWidgets for its fake clock.
  testWidgets('the laser goes out when the watch falls silent, and comes back with movement', (tester) async {
    ws.connect192();
    await fromWatch('command', RemoteCommands.modeLaser);

    // A finger held still sends empty movement, which keeps the laser on.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
      await fromWatch('move', [0.0, 0.0]);
    }
    expect(ws.sent, [RemoteCommands.modeLaser]);

    await tester.pump(WearBridge.laserSilence);
    expect(ws.sent, [RemoteCommands.modeLaser, RemoteCommands.laserOff, RemoteCommands.modeArrow]);

    ws.sent.clear();
    await fromWatch('move', [3.0, 4.0]);
    expect(ws.sent, [RemoteCommands.modeLaser, ('LASER', 3.0, 4.0)]);

    await fromWatch('command', RemoteCommands.laserOff);
    await tester.pump(WearBridge.laserSilence * 2);
    expect(ws.sent.last, RemoteCommands.laserOff);
  });

  group('over the Bluetooth keyboard', () {
    const ctrl = BtKeyMapping.modLCtrl;

    test('the watch is told the computer and that there is no slide to show', () async {
      await fromWatch('hello');
      keyboard.set(BtHidConnectionState.advertising, target: 'berat-cachyos');
      expect(states().last['link'], 'connecting');

      keyboard.set(BtHidConnectionState.connected, computer: 'berat-cachyos');
      expect(states().last, {
        'link': 'connected',
        'mode': 'bluetooth',
        'pc': 'berat-cachyos',
        'running': false,
        'laserAnywhere': false,
        'blankAnywhere': false,
        'viewer': false,
        'current': 0,
        'total': 0,
        'pointer': 'laser',
        ...noClock,
      });

      keyboard.set(BtHidConnectionState.disconnected);
      expect(states().last['link'], 'disconnected');
    });

    test('a keyboard waiting for any computer is not connecting', () async {
      await fromWatch('hello');
      keyboard.set(BtHidConnectionState.advertising);
      expect(states().last['link'], 'disconnected');
    });

    test('commands go out as the keys the Bluetooth remote sends', () async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      for (final command in [RemoteCommands.next, RemoteCommands.prev, RemoteCommands.start, RemoteCommands.end]) {
        await fromWatch('command', command);
      }
      expect(keyboard.sent, [
        (0, BtKeyMapping.keyPageDown),
        (0, BtKeyMapping.keyPageUp),
        (0, BtKeyMapping.keyF5),
        (0, BtKeyMapping.keyEscape),
      ]);
      expect(ws.sent, isEmpty);
    });

    test('the laser is the program\'s shortcut and the mouse', () async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      await fromWatch('command', RemoteCommands.modeLaser);
      // Half the Wi-Fi touchpad's units; the fraction waits for more movement.
      await fromWatch('move', [9.0, -4.0]);
      await fromWatch('move', [1.0, 0.0]);
      await fromWatch('move', [600.0, 0.0]);
      await fromWatch('command', RemoteCommands.laserOff);
      expect(keyboard.sent, [
        (ctrl, BtKeyMapping.keyL),
        ('mouse', 5, -2),
        ('mouse', 127, 0),
        ('mouse', 127, 0),
        ('mouse', 46, 0),
        (ctrl, BtKeyMapping.keyA),
      ]);
    });

    test('the picked program decides the laser\'s keys', () async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      // Impress has no laser shortcut: the mouse cursor is the laser.
      program = BtTarget.impress;
      await fromWatch('command', RemoteCommands.modeLaser);
      await fromWatch('move', [20.0, 0.0]);
      await fromWatch('command', RemoteCommands.laserOff);
      expect(keyboard.sent, [('mouse', 10, 0)]);

      keyboard.sent.clear();
      program = BtTarget.wps;
      await fromWatch('command', RemoteCommands.modeLaser);
      expect(keyboard.sent, [(ctrl, BtKeyMapping.keyA), (ctrl, BtKeyMapping.keyR)]);
    });

    test('the watch is told that the laser is the cursor in Impress', () async {
      program = BtTarget.impress;
      await fromWatch('hello');
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      expect(states().last['pointer'], 'cursor');

      program = BtTarget.powerpoint;
      picked.value++;
      expect(states().last['pointer'], 'laser');
    });

    test('Wi-Fi comes first when both are connected', () async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      ws.connect192();
      await fromWatch('hello');
      expect(states().last['mode'], 'wifi');
      await fromWatch('command', RemoteCommands.next);
      expect(ws.sent, [RemoteCommands.next]);
      expect(keyboard.sent, isEmpty);
    });

    testWidgets('Google Slides\' laser key, a toggle, stays off when the finger lifts after a silence', (tester) async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      program = BtTarget.googleSlides;
      await fromWatch('command', RemoteCommands.modeLaser);
      await tester.pump(WearBridge.laserSilence);
      await fromWatch('command', RemoteCommands.laserOff);
      await fromWatch('command', RemoteCommands.modeArrow);
      // On, off; a third L would turn it on with nobody pointing.
      expect(keyboard.sent, [(0, BtKeyMapping.keyL), (0, BtKeyMapping.keyL)]);
    });

    test('a second Start on a site ends its show', () async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      program = BtTarget.googleSlides;
      await fromWatch('command', RemoteCommands.start);
      await fromWatch('command', RemoteCommands.start);
      await fromWatch('command', RemoteCommands.start);
      expect(keyboard.sent, [
        (ctrl, BtKeyMapping.keyF5),
        (0, BtKeyMapping.keyEscape),
        (ctrl, BtKeyMapping.keyF5),
      ]);
    });

    testWidgets('the laser goes out when the watch falls silent', (tester) async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      await fromWatch('command', RemoteCommands.modeLaser);
      await tester.pump(WearBridge.laserSilence);
      // LASER_OFF, then MODE_ARROW: PowerPoint's arrow that hides by itself.
      expect(keyboard.sent, [
        (ctrl, BtKeyMapping.keyL),
        (ctrl, BtKeyMapping.keyA),
        (ctrl, BtKeyMapping.keyA),
        (ctrl, BtKeyMapping.keyU),
      ]);
    });
  });

  test('the PC\'s answer to a watch command goes to the watch, in the phone\'s words', () async {
    ws.connect192();
    await fromWatch('command', RemoteCommands.next);
    clock = clock.add(const Duration(milliseconds: 400));
    ws
      ..error = const RemoteFailure(RemoteError.slideshowNotRunning)
      ..change();
    final errors = toWatch.where((call) => call.method == 'error').toList();
    expect(errors.single.arguments, {'text': 'text for NOT_RUNNING'});

    // The same failure object again (the remote screen has not cleared it).
    ws.change();
    expect(toWatch.where((call) => call.method == 'error').length, 1);
  });

  test('an error for a button pressed on the phone stays on the phone', () async {
    ws.connect192();
    await fromWatch('command', RemoteCommands.next);
    clock = clock.add(WearBridge.errorWindow + const Duration(seconds: 1));
    ws
      ..error = const RemoteFailure(RemoteError.noMedia)
      ..change();
    ws
      ..error = const ConnectionFailure(ConnectionError.closed)
      ..change();
    expect(toWatch.where((call) => call.method == 'error'), isEmpty);
  });

  group('the talk\'s clock', () {
    List<Map<Object?, Object?>> alertsSent() =>
        [for (final call in toWatch) if (call.method == 'alert') call.arguments as Map<Object?, Object?>];

    test('runs from the show\'s start for the length picked on the watch, and stops at its end', () async {
      await fromWatch('hello');
      await fromWatch('duration', 1200);
      expect(length, 1200);
      expect(states().last['duration'], 1200);

      ws
        ..connect192()
        ..running = true
        ..change();
      expect(states().last, containsPair('timerTarget', 1200));
      expect(states().last, containsPair('timerRunning', true));
      expect(states().last, containsPair('timerStart', clock.millisecondsSinceEpoch));

      ws
        ..running = false
        ..change();
      expect(states().last, containsPair('timerRunning', false));
    });

    test('a show started again runs from its own start', () async {
      await fromWatch('hello');
      ws
        ..connect192()
        ..running = true
        ..change();
      ws
        ..running = false
        ..change();
      clock = clock.add(const Duration(minutes: 18));
      ws
        ..running = true
        ..change();
      expect(states().last, containsPair('timerRunning', true));
      expect(states().last, containsPair('timerStart', clock.millisecondsSinceEpoch));
    });

    test('over Bluetooth it runs from the watch\'s start to its end', () async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      await fromWatch('hello');
      await fromWatch('command', RemoteCommands.start);
      expect(states().last, containsPair('timerRunning', true));
      await fromWatch('command', RemoteCommands.end);
      expect(states().last, containsPair('timerRunning', false));
    });

    test('over Bluetooth the phone\'s own Start and End run the timer it shows', () async {
      keyboard.set(BtHidConnectionState.connected, computer: 'PC');
      await fromWatch('hello');
      final timer = PresentationTimerController(clock: () => clock);
      addTearDown(timer.dispose);
      bridge.attachTimer(timer);
      await fromWatch('duration', 600);

      bridge.bluetoothKey(RemoteCommands.start);
      expect(timer.isRunning, isTrue);
      expect(states().last, containsPair('timerStart', clock.millisecondsSinceEpoch));
      bridge.bluetoothKey(RemoteCommands.end);
      expect(timer.isRunning, isFalse);
      expect(states().last, containsPair('timerRunning', false));
    });

    test('over Wi-Fi the Bluetooth keys do not touch the clock', () async {
      await fromWatch('hello');
      ws.connect192();
      final timer = PresentationTimerController(clock: () => clock);
      addTearDown(timer.dispose);
      bridge.attachTimer(timer);
      bridge.bluetoothKey(RemoteCommands.start);
      expect(timer.isRunning, isFalse);
    });

    test('the phone\'s timer is the clock while it runs, and the length is shared', () async {
      await fromWatch('hello');
      // As the remote screen sets it up from the settings (bindTimerToSettings).
      final timer = PresentationTimerController(clock: () => clock)..warningTimes = (() => [300, 60]);
      addTearDown(timer.dispose);
      length = 900;
      bridge.attachTimer(timer);
      // The watch's length is the phone timer's.
      expect(timer.targetSeconds, 900);

      // A length picked on the phone is the watch's.
      timer.setDuration(600);
      expect(length, 600);
      expect(states().last['duration'], 600);

      timer.start();
      expect(states().last, containsPair('timerTarget', 600));
      expect(states().last, containsPair('timerStart', clock.millisecondsSinceEpoch));

      // Its warnings go to the watch with the settings' pattern.
      clock = clock.add(const Duration(seconds: 301));
      timer.tick();
      expect(alertsSent(), [
        {'kind': 'warning', 'seconds': 300, 'pattern': 'double'},
      ]);
      clock = clock.add(const Duration(seconds: 300));
      timer.tick();
      expect(alertsSent().last, {'kind': 'timeUp', 'seconds': 0, 'pattern': 'triple'});

      // The remote screen closed: the watch keeps counting the same talk.
      final started = timer.startTime!.millisecondsSinceEpoch;
      bridge.detachTimer();
      expect(states().last, containsPair('timerRunning', true));
      expect(states().last, containsPair('timerStart', started));
    });

    test('with the remote screen open the show starts its timer, and its end resets it', () async {
      await fromWatch('hello');
      final timer = PresentationTimerController(clock: () => clock);
      addTearDown(timer.dispose);
      bridge.attachTimer(timer);
      await fromWatch('duration', 60);

      ws
        ..connect192()
        ..running = true
        ..change();
      // The phone shows the clock the watch shows.
      expect(timer.isRunning, isTrue);
      expect(timer.targetSeconds, 60);
      expect(states().last, containsPair('timerTarget', 60));
      expect(states().last, containsPair('timerStart', clock.millisecondsSinceEpoch));

      ws
        ..running = false
        ..change();
      expect(timer.isRunning, isFalse);
      expect(timer.elapsedSeconds, 0);
      expect(states().last, containsPair('timerRunning', false));
    });

    test('a timer the user paused goes on when the show starts', () async {
      await fromWatch('hello');
      final timer = PresentationTimerController(clock: () => clock);
      addTearDown(timer.dispose);
      bridge.attachTimer(timer);
      timer.setDuration(600, start: true);
      clock = clock.add(const Duration(seconds: 30));
      timer.pause();

      ws
        ..connect192()
        ..running = true
        ..change();
      expect(timer.isRunning, isTrue);
      expect(timer.elapsedSeconds, 30);
      expect(states().last, containsPair('timerRunning', true));
    });

    test('the remote screen opened during the show takes over the watch\'s clock', () async {
      await fromWatch('hello');
      await fromWatch('duration', 600);
      ws
        ..connect192()
        ..running = true
        ..change();
      final started = clock;
      clock = clock.add(const Duration(seconds: 90));

      final timer = PresentationTimerController(clock: () => clock);
      addTearDown(timer.dispose);
      bridge.attachTimer(timer);
      expect(timer.isRunning, isTrue);
      expect(timer.targetSeconds, 600);
      expect(timer.elapsedSeconds, 90);
      expect(states().last, containsPair('timerStart', started.millisecondsSinceEpoch));

      // Closed again: the watch's clock goes on from the same start.
      bridge.detachTimer();
      expect(states().last, containsPair('timerRunning', true));
      expect(states().last, containsPair('timerStart', started.millisecondsSinceEpoch));
    });

    test('a time-up without vibration is still told', () async {
      await fromWatch('hello');
      alerts = const TimerAlerts();
      final timer = PresentationTimerController(clock: () => clock);
      addTearDown(timer.dispose);
      bridge.attachTimer(timer);
      timer.setDuration(60, start: true);
      clock = clock.add(const Duration(seconds: 61));
      timer.tick();
      expect(alertsSent().single, {'kind': 'timeUp', 'seconds': 0, 'pattern': ''});
    });
  });
}
