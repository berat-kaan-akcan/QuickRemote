import 'package:flutter_test/flutter_test.dart';
import 'package:quick_remote_pc/services/input/command_router.dart';
import 'package:quick_remote_shared/quick_remote_shared.dart';

import 'fakes.dart';

void main() {
  late FakeInputService service;

  setUp(() => service = FakeInputService());

  List<String> run(String command) {
    CommandRouter.execute(service, command);
    return service.calls;
  }

  test('every allowed command reaches exactly one InputService method', () {
    // REFRESH_STATE is handled by the server itself, never routed.
    for (final command in RemoteCommands.allowedCommands.difference({RemoteCommands.refreshState})) {
      service.calls.clear();
      expect(run(command), hasLength(1), reason: command);
    }
  });

  test('different commands map to different methods', () {
    final methods = <String, String>{};
    for (final command in RemoteCommands.allowedCommands.difference({
      RemoteCommands.refreshState,
      RemoteCommands.laserCursor, // legacy alias
    })) {
      service.calls.clear();
      final method = run(command).single;
      expect(methods[method], isNull, reason: '$command and ${methods[method]} both call $method');
      methods[method] = command;
    }
  });

  test('WPS_TAKE_OVER reports why it could not take over', () async {
    final errors = <RemoteError>[];
    service.onCommandError = (error, [info]) => errors.add(error);
    run(RemoteCommands.wpsTakeOver);
    await pumpEventQueue();
    expect(service.calls, ['takeOverWps']);
    expect(errors, isEmpty);
    service.takeOverError = RemoteError.wpsTakeOverNotClosed;
    run(RemoteCommands.wpsTakeOver);
    await pumpEventQueue();
    expect(errors, [RemoteError.wpsTakeOverNotClosed]);
  });

  group('prefix commands', () {
    test('SET_KEEP_INK is parsed for the server and calls nothing', () {
      expect(run(RemoteCommands.keepInk(true)), isEmpty);
      expect(CommandRouter.keepInkSwitch('SET_KEEP_INK:1'), isTrue);
      expect(CommandRouter.keepInkSwitch('SET_KEEP_INK:0'), isFalse);
      expect(CommandRouter.keepInkSwitch('SET_KEEP_INK:2'), isNull);
      expect(CommandRouter.keepInkSwitch('NEXT'), isNull);
    });

    test('the slide commands carry the sender\'s keepInk', () {
      for (final command in [RemoteCommands.next, RemoteCommands.prev, RemoteCommands.start, RemoteCommands.startAt(4)]) {
        CommandRouter.execute(service, command, keepInk: true);
      }
      run(RemoteCommands.next);
      expect(service.inkChoices, [
        'slideNext:keep',
        'slidePrev:keep',
        'slideStart:keep',
        'slideStartAt:4:keep',
        'slideNext:clear',
      ]);
    });

    test('SLIDE_PREVIEW and SLIDE_THUMB are parsed for the server, not routed', () {
      expect(run(RemoteCommands.slidePreview(true)), isEmpty);
      expect(run(RemoteCommands.slideThumb(3)), isEmpty);
      expect(CommandRouter.previewSwitch('SLIDE_PREVIEW:1'), isTrue);
      expect(CommandRouter.previewSwitch('SLIDE_PREVIEW:0'), isFalse);
      expect(CommandRouter.previewSwitch('SLIDE_PREVIEW:2'), isNull);
      expect(CommandRouter.previewSwitch('NEXT'), isNull);
      expect(CommandRouter.thumbSlide('SLIDE_THUMB:12'), 12);
      expect(CommandRouter.thumbSlide('SLIDE_THUMB:0'), isNull);
      expect(CommandRouter.thumbSlide('SLIDE_THUMB:x'), isNull);
    });

    test('START_AT accepts 1..9999', () {
      expect(run('START_AT:1'), ['slideStartAt:1']);
      service.calls.clear();
      expect(run('START_AT:9999'), ['slideStartAt:9999']);
      service.calls.clear();
      expect(run('START_AT:0'), isEmpty);
      expect(run('START_AT:10000'), isEmpty);
      expect(run('START_AT:-3'), isEmpty);
      expect(run('START_AT:1e3'), isEmpty);
      expect(run('START_AT:'), isEmpty);
    });

    test('VOLUME_SET accepts 0..100', () {
      expect(run('VOLUME_SET:0'), ['setVolume:0']);
      service.calls.clear();
      expect(run('VOLUME_SET:100'), ['setVolume:100']);
      service.calls.clear();
      expect(run('VOLUME_SET:101'), isEmpty);
      expect(run('VOLUME_SET:50;LOCK'), isEmpty);
    });

    List<String> fresh(String command) {
      service.calls.clear();
      return run(command);
    }

    test('SET_PEN_WIDTH takes a level from 1 to 5', () {
      expect(fresh('SET_PEN_WIDTH:1'), ['setPenWidth:1']);
      expect(fresh('SET_PEN_WIDTH:5'), ['setPenWidth:5']);
      expect(fresh('SET_PEN_WIDTH:0'), isEmpty);
      expect(fresh('SET_PEN_WIDTH:6'), isEmpty);
      expect(fresh('SET_PEN_WIDTH:x'), isEmpty);
    });

    test('SET_LASER_TRAIL takes 0 or 1', () {
      expect(fresh('SET_LASER_TRAIL:1'), ['setLaserTrail:true']);
      expect(fresh('SET_LASER_TRAIL:0'), ['setLaserTrail:false']);
      expect(fresh('SET_LASER_TRAIL:2'), isEmpty);
      expect(fresh('SET_LASER_TRAIL:on'), isEmpty);
    });

    test('SET_LASER_STYLE takes a 24-bit color and a size from 1 to 3', () {
      expect(fresh('SET_LASER_STYLE:255:1'), ['setLaserStyle:255:1']);
      expect(fresh('SET_LASER_STYLE:16777215:3'), ['setLaserStyle:16777215:3']);
      expect(fresh('SET_LASER_STYLE:16777216:2'), isEmpty);
      expect(fresh('SET_LASER_STYLE:255:4'), isEmpty);
      expect(fresh('SET_LASER_STYLE:255'), isEmpty);
      expect(fresh('SET_LASER_STYLE:-1:2'), isEmpty);
      expect(fresh('SET_LASER_STYLE:255:2:9'), isEmpty);
    });

    test('SET_PEN_COLOR accepts 24-bit values only', () {
      expect(run('SET_PEN_COLOR:16777215'), ['setPenColor:16777215']);
      service.calls.clear();
      expect(run('SET_PEN_COLOR:16777216'), isEmpty);
      expect(run('SET_PEN_COLOR'), isEmpty);
    });

    test('SET_HIGHLIGHTER_COLOR goes to the highlighter, not the pen', () {
      expect(run('SET_HIGHLIGHTER_COLOR:65535'), ['setHighlighterColor:65535']);
      service.calls.clear();
      expect(run('SET_HIGHLIGHTER_COLOR:-1'), isEmpty);
    });
  });

  test('ignores unknown commands', () {
    expect(run('RM_RF'), isEmpty);
  });
}
