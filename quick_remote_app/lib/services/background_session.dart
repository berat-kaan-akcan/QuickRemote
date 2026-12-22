import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Keeps the app running while the phone is locked or the app is in the
/// background (SessionService.kt: an Android foreground service holding a
/// wake lock), but only while a remote screen or the Bluetooth connect screen
/// is open (Android drops the Bluetooth keyboard registration of a background
/// app without one). Enabled at launch, it would hold the lock and show its
/// notification for as long as the app runs, connected or not.
///
/// Needs no battery optimization exemption: a foreground service is enough
/// (Google Play allows that exemption only for a few kinds of apps).
///
/// Every [acquire] must be paired with one [release].
class BackgroundSession {
  BackgroundSession._();

  static const _channel = MethodChannel('com.quickremote.quick_remote_app/session');

  /// The notification's text in the UI language, kept current by the app
  /// (main.dart). Read when the service starts.
  static String notificationText = '';

  static int _holders = 0;
  static bool _running = false;

  /// The notification permission is asked once per app run (Android 13+;
  /// without it the service runs, its notification is not shown).
  static bool _askedNotification = false;

  static Future<void> _queue = Future.value();

  /// Completes once the service runs (or could not be started).
  static Future<void> acquire() {
    _holders++;
    return _sync();
  }

  static void release() {
    if (_holders > 0) _holders--;
    _sync();
  }

  // Serialized, because screens open and close faster than the platform answers.
  static Future<void> _sync() {
    if (!Platform.isAndroid) return Future.value();
    return _queue = _queue.then((_) => _apply()).catchError((Object e) {
      debugPrint('Background execution error: $e');
    });
  }

  static Future<void> _apply() async {
    final wanted = _holders > 0;
    if (wanted == _running) return;
    if (!wanted) {
      await _channel.invokeMethod<void>('stop');
      _running = false;
      return;
    }
    if (!_askedNotification) {
      _askedNotification = true;
      if (await Permission.notification.isDenied) {
        await Permission.notification.request();
      }
    }
    // The screen may have closed while the permission dialog was open.
    if (_holders == 0) return;
    final started = await _channel.invokeMethod<bool>('start', {
      'title': 'QuickRemote',
      'text': notificationText,
    });
    _running = started == true;
    if (!_running) debugPrint('Background execution could not be enabled');
  }
}
