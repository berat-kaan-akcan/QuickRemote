import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quick_remote_pc/services/server/auth_manager.dart';

void main() {
  late DateTime now;
  late AuthManager auth;

  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    auth = AuthManager(clock: () => now);
  });

  void failTimes(String ip, int times) {
    for (var i = 0; i < times; i++) {
      auth.recordFailedAttempt(ip);
    }
  }

  group('generatePin', () {
    test('produces six digits without a leading zero', () {
      for (var i = 0; i < 200; i++) {
        expect(auth.generatePin(), matches(RegExp(r'^[1-9]\d{5}$')));
      }
    });
  });

  group('verifyPin', () {
    test('accepts only the exact PIN', () {
      expect(AuthManager.verifyPin('482913', '482913'), isTrue);
      expect(AuthManager.verifyPin('482914', '482913'), isFalse);
      expect(AuthManager.verifyPin('48291', '482913'), isFalse);
      expect(AuthManager.verifyPin('4829130', '482913'), isFalse);
      expect(AuthManager.verifyPin('', '482913'), isFalse);
    });

    test('never matches when no PIN is set', () {
      expect(AuthManager.verifyPin('', ''), isFalse);
    });
  });

  group('per-IP blocking', () {
    test('blocks after the maximum failures and unblocks after the timeout', () {
      failTimes('10.0.0.5', AuthManager.maxFailedAttemptsPerIp - 1);
      expect(auth.canAttemptAuth('10.0.0.5'), isTrue);

      auth.recordFailedAttempt('10.0.0.5');
      expect(auth.isIPBlocked('10.0.0.5'), isTrue);
      expect(auth.canAttemptAuth('10.0.0.5'), isFalse);
      expect(auth.canAttemptAuth('10.0.0.6'), isTrue, reason: 'other IPs are unaffected');

      now = now.add(AuthManager.ipBlockDuration + const Duration(seconds: 1));
      expect(auth.canAttemptAuth('10.0.0.5'), isTrue);
      expect(auth.getFailedAttempts('10.0.0.5'), 0);
    });

    test('a socket opened before the block cannot keep guessing', () {
      // The slot is taken while the IP is still allowed...
      expect(auth.tryReservePending('10.0.0.5'), isTrue);
      // ...then other sockets from the same IP exhaust its attempts.
      failTimes('10.0.0.5', AuthManager.maxFailedAttemptsPerIp);
      // The per-attempt check must refuse the still-open socket.
      expect(auth.canAttemptAuth('10.0.0.5'), isFalse);
    });

    test('a successful login clears the failure count', () {
      failTimes('10.0.0.5', 3);
      auth.recordSuccessfulAuth('10.0.0.5');
      expect(auth.getFailedAttempts('10.0.0.5'), 0);
    });
  });

  group('blocks that grow', () {
    /// Fails until [ip] is blocked; returns how long the block lasts.
    Duration block(String ip) {
      final start = now;
      failTimes(ip, AuthManager.maxFailedAttemptsPerIp);
      while (auth.isIPBlocked(ip)) {
        now = now.add(const Duration(seconds: 30));
      }
      return now.difference(start) - const Duration(seconds: 30);
    }

    test('every further block of an address lasts twice as long, up to the limit', () {
      final blocks = [for (var i = 0; i < 8; i++) block('10.0.0.5')];
      expect(blocks.map((b) => b.inMinutes), [1, 2, 4, 8, 16, 32, 60, 60]);
      expect(block('10.0.0.6').inMinutes, 1, reason: 'another address starts from the beginning');
    });

    test('a failure while blocked does not make the block longer', () {
      failTimes('10.0.0.5', AuthManager.maxFailedAttemptsPerIp + 3);
      now = now.add(AuthManager.ipBlockDuration + const Duration(seconds: 1));
      expect(auth.isIPBlocked('10.0.0.5'), isFalse);
    });

    test('the right PIN forgets the earlier blocks', () {
      block('10.0.0.5');
      block('10.0.0.5');
      auth.recordSuccessfulAuth('10.0.0.5');
      expect(block('10.0.0.5').inMinutes, 1);
    });
  });

  group('pending connection limits', () {
    test('caps unauthenticated sockets per IP and releases slots', () {
      for (var i = 0; i < AuthManager.maxPendingPerIp; i++) {
        expect(auth.tryReservePending('10.0.0.5'), isTrue);
      }
      expect(auth.tryReservePending('10.0.0.5'), isFalse);
      expect(auth.tryReservePending('10.0.0.6'), isTrue);

      auth.releasePending('10.0.0.5');
      expect(auth.tryReservePending('10.0.0.5'), isTrue);
    });

    test('caps unauthenticated sockets in total', () {
      var granted = 0;
      for (var i = 0; i < AuthManager.maxPendingTotal + 10; i++) {
        if (auth.tryReservePending('10.0.1.$i')) granted++;
      }
      expect(granted, AuthManager.maxPendingTotal);
    });

    test('refuses new sockets from a blocked IP', () {
      failTimes('10.0.0.5', AuthManager.maxFailedAttemptsPerIp);
      expect(auth.tryReservePending('10.0.0.5'), isFalse);
      expect(auth.pendingCount('10.0.0.5'), 0);
    });

    test('ignores releases without a reservation', () {
      auth.releasePending('10.0.0.9');
      for (var i = 0; i < AuthManager.maxPendingTotal; i++) {
        expect(auth.tryReservePending('10.0.2.$i'), isTrue);
      }
      expect(auth.tryReservePending('10.0.3.1'), isFalse);
    });
  });

  group('global rate limit', () {
    test('pauses pairing when failures come from many IPs', () {
      // Few failures per IP, so no single IP is ever blocked.
      for (var i = 0; i <= AuthManager.maxGlobalFailures; i++) {
        auth.recordFailedAttempt('10.0.4.$i');
      }
      expect(auth.isGloballyPaused, isTrue);
      expect(auth.canAttemptAuth('10.0.9.9'), isFalse);
      expect(auth.tryReservePending('10.0.9.9'), isFalse);

      now = now.add(AuthManager.globalPauseDuration + const Duration(seconds: 1));
      expect(auth.canAttemptAuth('10.0.9.9'), isTrue);
    });

    test('forgets failures older than the window', () {
      for (var i = 0; i < AuthManager.maxGlobalFailures; i++) {
        auth.recordFailedAttempt('10.0.5.$i');
      }
      now = now.add(AuthManager.globalFailureWindow + const Duration(seconds: 1));
      auth.recordFailedAttempt('10.0.6.1');
      expect(auth.isGloballyPaused, isFalse);
    });

    test('reports only the failure that starts the pause', () {
      final started = [
        for (var i = 0; i <= AuthManager.maxGlobalFailures; i++) auth.recordFailedAttempt('10.0.7.$i'),
      ];
      expect(started.last, isTrue);
      expect(started.take(AuthManager.maxGlobalFailures), everyElement(isFalse));
    });
  });

  group('slow guessing', () {
    test('wrong PINs add up to a pause, however far apart they come', () {
      final started = <bool>[];
      for (var i = 0; i < AuthManager.maxFailuresBetweenPauses; i++) {
        started.add(auth.recordFailedAttempt('10.0.8.$i'));
        now = now.add(const Duration(minutes: 10));
      }
      expect(started.last, isTrue, reason: 'the caller replaces the PIN');
      expect(started.where((s) => s), hasLength(1));
    });

    test('every further pause lasts twice as long, up to the limit', () {
      final pauses = <int>[];
      for (var pause = 0; pause < 8; pause++) {
        for (var i = 0; i <= AuthManager.maxGlobalFailures; i++) {
          auth.recordFailedAttempt('10.$pause.1.$i');
        }
        pauses.add(auth.pauseDuration.inMinutes);
        now = now.add(auth.pauseDuration - const Duration(seconds: 1));
        expect(auth.isGloballyPaused, isTrue);
        now = now.add(const Duration(seconds: 2));
        expect(auth.isGloballyPaused, isFalse);
      }
      expect(pauses, [1, 2, 4, 8, 16, 32, 60, 60]);
    });

    // A new PIN alone does not help: a guess is as likely to hit the new one.
    // Only fewer guesses do.
    for (final addresses in [1, 8, 250]) {
      test('$addresses addresses get few guesses in a day', () {
        final end = now.add(const Duration(hours: 24));
        var guesses = 0;
        var next = 0;
        while (now.isBefore(end)) {
          for (var i = 0; i < addresses; i++) {
            final ip = '10.1.0.${(next + i) % addresses}';
            if (!auth.canAttemptAuth(ip)) continue;
            auth.recordFailedAttempt(ip);
            guesses++;
            next += i + 1;
            break;
          }
          // 20 a minute: just under the limit of the one-minute window.
          now = now.add(const Duration(seconds: 3, milliseconds: 10));
        }
        expect(guesses, lessThan(1500)); // 0.17 % of the PINs
      });
    }
  });

  group('clientKey', () {
    String key(String address) => AuthManager.clientKey(InternetAddress(address));

    test('maps IPv4-mapped IPv6 to the plain IPv4 address', () {
      expect(key('::ffff:192.168.1.20'), '192.168.1.20');
      expect(key('192.168.1.20'), '192.168.1.20');
    });

    test('groups IPv6 addresses by /64', () {
      expect(key('2001:db8:1:2:aaaa::1'), key('2001:db8:1:2:bbbb::9'));
      expect(key('2001:db8:1:2::1'), '2001:db8:1:2::/64');
      expect(key('2001:db8:1:3::1'), isNot(key('2001:db8:1:2::1')));
    });

    test('handles a missing address', () {
      expect(AuthManager.clientKey(null), '');
    });
  });

  test('reset clears every limit', () {
    failTimes('10.0.0.5', AuthManager.maxFailedAttemptsPerIp);
    auth.tryReservePending('10.0.0.7');
    now = now.add(AuthManager.ipBlockDuration + const Duration(seconds: 1));
    expect(auth.isIPBlocked('10.0.0.5'), isFalse);
    failTimes('10.0.0.5', AuthManager.maxFailedAttemptsPerIp);
    auth.reset();
    expect(auth.canAttemptAuth('10.0.0.5'), isTrue);
    expect(auth.pendingCount('10.0.0.7'), 0);
    failTimes('10.0.0.5', AuthManager.maxFailedAttemptsPerIp);
    now = now.add(AuthManager.ipBlockDuration + const Duration(seconds: 1));
    expect(auth.isIPBlocked('10.0.0.5'), isFalse, reason: 'the length of the blocks starts over');
  });
}
