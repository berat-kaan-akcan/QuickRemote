import 'package:flutter/foundation.dart';
import 'package:quick_remote_shared/quick_remote_shared.dart';
import 'input_service.dart';

/// Parses a validated remote command string and routes it to the platform
/// [InputService]. Shared by every platform so parameter parsing and
/// validation behave identically everywhere.
class CommandRouter {
  /// [keepInk]: the sending phone's SET_KEEP_INK, for the slide commands.
  static void execute(InputService service, String command, {bool keepInk = false}) {
    final isPen = command.startsWith('SET_PEN_COLOR:');
    if (isPen || command.startsWith('SET_HIGHLIGHTER_COLOR:')) {
      final bgr = parseIntArg(command, min: 0, max: 0xFFFFFF);
      if (bgr == null) {
        debugPrint('Invalid BGR color value in $command (must be 0-16777215)');
      } else if (isPen) {
        service.setPenColor(bgr);
      } else {
        service.setHighlighterColor(bgr);
      }
      return;
    }

    if (command.startsWith('SET_PEN_WIDTH:')) {
      final level = parseIntArg(command, min: 1, max: RemoteCommands.penWidthLevels);
      if (level == null) {
        debugPrint('Invalid width in $command (must be 1-${RemoteCommands.penWidthLevels})');
      } else {
        service.setPenWidth(level);
      }
      return;
    }

    if (command.startsWith('SET_LASER_STYLE:')) {
      // SET_LASER_STYLE:<bgr>:<size>
      final parts = command.split(':');
      final bgr = parts.length == 3 ? _strictInt(parts[1]) : null;
      final size = parts.length == 3 ? _strictInt(parts[2]) : null;
      if (bgr == null || bgr > 0xFFFFFF || size == null || size < 1 || size > RemoteCommands.laserSizeLevels) {
        debugPrint('Invalid laser style in $command');
      } else {
        service.setLaserStyle(bgr, size);
      }
      return;
    }

    if (command.startsWith('SET_LASER_TRAIL:')) {
      final on = parseIntArg(command, min: 0, max: 1);
      if (on == null) {
        debugPrint('Invalid value in $command (must be 0 or 1)');
      } else {
        service.setLaserTrail(on == 1);
      }
      return;
    }

    if (command.startsWith('START_AT:')) {
      final slideNumber = parseIntArg(command, min: 1, max: 9999);
      if (slideNumber != null) {
        service.slideStartAt(slideNumber, keepInk: keepInk);
      }
      return;
    }

    if (command.startsWith('SET_KEEP_INK:') ||
        command.startsWith('SLIDE_PREVIEW:') ||
        command.startsWith('SLIDE_THUMB:')) {
      // Per phone: the server handles them (keepInkSwitch, previewSwitch,
      // thumbSlide).
      return;
    }

    if (command.startsWith('VOLUME_SET:')) {
      final level = parseIntArg(command, min: 0, max: 100);
      if (level != null) {
        service.setVolume(level);
      } else {
        debugPrint('Invalid VOLUME_SET value in $command (must be 0-100)');
      }
      return;
    }

    switch (command) {
      case RemoteCommands.next:
        service.slideNext(keepInk: keepInk);
      case RemoteCommands.prev:
        service.slidePrev(keepInk: keepInk);
      case RemoteCommands.start:
        service.slideStart(keepInk: keepInk);
      case RemoteCommands.end:
        service.slideEnd();
      case RemoteCommands.blackScreen:
        service.blackScreen();
      case RemoteCommands.whiteScreen:
        service.whiteScreen();
      case RemoteCommands.eraseAll:
        service.eraseAllInk();
      case RemoteCommands.undoInk:
        service.undoInk();
      case RemoteCommands.lock:
        service.lockPC();
      case RemoteCommands.wpsTakeOver:
        service.takeOverWps().then((error) {
          if (error != null) service.onCommandError?.call(error);
        });

      // ── Çizim / imleç modları ──
      case RemoteCommands.laserCursor:
        service.toggleLaserCursor();
      case RemoteCommands.modeArrow:
        service.modeArrow();
      case RemoteCommands.modeLaser:
        service.modeLaser();
      case RemoteCommands.modePen:
        service.modePen();
      case RemoteCommands.modeHighlighter:
        service.modeHighlighter();
      case RemoteCommands.modeEraser:
        service.modeEraser();
      case RemoteCommands.modeSpotlight:
        service.modeSpotlight();
      case RemoteCommands.modeZoom:
        service.modeZoom();
      case RemoteCommands.laserOff:
        service.laserOff();

      // ── Fare ──
      case RemoteCommands.leftClick:
        service.leftClick();
      case RemoteCommands.rightClick:
        service.rightClick();
      case RemoteCommands.leftDown:
        service.leftDown();
      case RemoteCommands.leftUp:
        service.leftUp();

      // ── Ses kontrolü ──
      case RemoteCommands.volumeUp:
        service.volumeUp();
      case RemoteCommands.volumeDown:
        service.volumeDown();
      case RemoteCommands.volumeMute:
        service.volumeMute();

      // ── Sunum gömülü video ──
      case RemoteCommands.mediaPlayPause:
        service.pptMediaPlayPause();
      case RemoteCommands.mediaRewind:
        service.pptMediaRewind();

      // ── Sistem medya transport ──
      case RemoteCommands.sysMediaPlayPause:
        service.sysMediaPlayPause();
      case RemoteCommands.sysMediaNext:
        service.sysMediaNext();
      case RemoteCommands.sysMediaPrev:
        service.sysMediaPrev();
      case RemoteCommands.sysMediaStop:
        service.sysMediaStop();

      default:
        debugPrint('Unknown command: $command');
    }
  }

  /// The value of `SET_KEEP_INK:0/1`; null for any other command or a bad
  /// value.
  static bool? keepInkSwitch(String command) {
    if (!command.startsWith('SET_KEEP_INK:')) return null;
    final keep = parseIntArg(command, min: 0, max: 1);
    return keep == null ? null : keep == 1;
  }

  /// The value of `SLIDE_PREVIEW:0/1`; null for any other command.
  static bool? previewSwitch(String command) {
    if (!command.startsWith('SLIDE_PREVIEW:')) return null;
    final on = parseIntArg(command, min: 0, max: 1);
    return on == null ? null : on == 1;
  }

  /// The slide of `SLIDE_THUMB:n`; null for any other command or a bad n.
  static int? thumbSlide(String command) {
    if (!command.startsWith('SLIDE_THUMB:')) return null;
    return parseIntArg(command, min: 1, max: 9999);
  }

  /// Digits only (no sign, no spaces), at most 8 of them.
  static int? _strictInt(String text) => RegExp(r'^\d{1,8}$').hasMatch(text) ? int.parse(text) : null;

  /// Parses the integer after the first ':' of a `PREFIX:value` command.
  /// Returns null when missing, non-numeric or outside [min]..[max].
  @visibleForTesting
  static int? parseIntArg(String command, {int? min, int? max}) {
    final idx = command.indexOf(':');
    if (idx < 0) return null;
    final value = int.tryParse(command.substring(idx + 1));
    if (value == null) return null;
    if (min != null && value < min) return null;
    if (max != null && value > max) return null;
    return value;
  }
}
