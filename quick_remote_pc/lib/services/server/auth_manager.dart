import 'dart:collection';
import 'dart:io';
import 'dart:math';

/// PIN generation and rate limiting for the pairing handshake.
///
/// Limits apply per remote IP and globally, and they are checked both when a
/// socket opens and for every PIN attempt, so sockets opened before an IP was
/// blocked cannot keep guessing.
///
/// Every further block of an address, and every further pause of all pairing,
/// lasts twice as long as the one before, up to [maxWait]. That, not a new
/// PIN, is what keeps slow guessing hopeless: a guess is as likely to hit the
/// new PIN as the old one, so only fewer guesses help. Stopping the server
/// ([reset]) starts over.
class AuthManager {
  AuthManager({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  static const pinLength = 6;

  static const maxFailedAttemptsPerIp = 5;

  /// The first block of an address.
  static const ipBlockDuration = Duration(seconds: 60);

  /// The longest block of an address and the longest pause.
  static const maxWait = Duration(hours: 1);

  /// Unauthenticated sockets allowed at once, per IP and in total.
  static const maxPendingPerIp = 3;
  static const maxPendingTotal = 32;

  /// More than [maxGlobalFailures] wrong PINs within [globalFailureWindow],
  /// from any number of IPs, pauses all new pairing, the first time for
  /// [globalPauseDuration]. So do [maxFailuresBetweenPauses] in all, however
  /// slowly they come. Clients that are already authenticated are not affected.
  static const maxGlobalFailures = 20;
  static const globalFailureWindow = Duration(seconds: 60);
  static const maxFailuresBetweenPauses = 50;
  static const globalPauseDuration = Duration(seconds: 60);

  final DateTime Function() _now;
  final Random _rng = Random.secure();

  final Map<String, int> _failedAttempts = {};
  final Map<String, DateTime> _blockedIPs = {};

  /// How often each address was blocked since its last right PIN.
  final Map<String, int> _blockCounts = {};
  final Map<String, int> _pending = {};
  int _pendingTotal = 0;
  final Queue<DateTime> _recentFailures = Queue();
  DateTime? _globalPauseUntil;
  int _failuresSincePause = 0;
  int _pauseCount = 0;

  /// How long the last pause of all pairing lasts, from its start.
  Duration get pauseDuration => _pauseDuration;
  Duration _pauseDuration = Duration.zero;

  /// [first], doubled for each of the [earlier] times, at most [maxWait].
  static Duration _doubled(Duration first, int earlier) {
    var wait = first;
    for (var i = 0; i < earlier && wait < maxWait; i++) {
      wait *= 2;
    }
    return wait < maxWait ? wait : maxWait;
  }

  /// The key that rate limits are counted under for [address].
  ///
  /// The server listens dual-stack, so IPv4 clients arrive as `::ffff:a.b.c.d`;
  /// those count as the plain IPv4 address. An IPv6 host can pick any address
  /// in its /64 (privacy extensions), so all of a /64 shares one key.
  static String clientKey(InternetAddress? address) {
    if (address == null) return '';
    if (address.type != InternetAddressType.IPv6) return address.address;
    final raw = address.rawAddress;
    final v4Mapped = raw.take(10).every((b) => b == 0) && raw[10] == 0xff && raw[11] == 0xff;
    if (v4Mapped) return raw.sublist(12).join('.');
    final groups = [for (var i = 0; i < 8; i += 2) ((raw[i] << 8) | raw[i + 1]).toRadixString(16)];
    return '${groups.join(':')}::/64';
  }

  String generatePin() {
    const min = 100000; // 10^(pinLength - 1): no leading zeros
    return (min + _rng.nextInt(900000)).toString();
  }

  bool isIPBlocked(String ip) {
    final blockedUntil = _blockedIPs[ip];
    if (blockedUntil == null) return false;
    if (_now().isAfter(blockedUntil)) {
      _blockedIPs.remove(ip);
      _failedAttempts.remove(ip);
      return false;
    }
    return true;
  }

  bool get isGloballyPaused {
    final until = _globalPauseUntil;
    if (until == null) return false;
    if (_now().isAfter(until)) {
      _globalPauseUntil = null;
      return false;
    }
    return true;
  }

  /// Whether [ip] may submit a PIN now. Call for every attempt.
  bool canAttemptAuth(String ip) => !isIPBlocked(ip) && !isGloballyPaused;

  /// Reserves a slot for a new unauthenticated socket from [ip]. Returns false
  /// when the connection must be refused. Every successful reservation must be
  /// matched by one [releasePending] call.
  bool tryReservePending(String ip) {
    if (!canAttemptAuth(ip)) return false;
    if (_pendingTotal >= maxPendingTotal) return false;
    final current = _pending[ip] ?? 0;
    if (current >= maxPendingPerIp) return false;
    _pending[ip] = current + 1;
    _pendingTotal++;
    return true;
  }

  void releasePending(String ip) {
    final current = _pending[ip];
    if (current == null) return;
    if (current <= 1) {
      _pending.remove(ip);
    } else {
      _pending[ip] = current - 1;
    }
    _pendingTotal--;
  }

  int pendingCount(String ip) => _pending[ip] ?? 0;

  /// Compares in constant time so response timing does not leak how many
  /// leading digits were right.
  static bool verifyPin(String candidate, String pin) {
    if (pin.isEmpty) return false;
    final a = candidate.codeUnits;
    final b = pin.codeUnits;
    var diff = a.length ^ b.length;
    for (var i = 0; i < b.length; i++) {
      diff |= (i < a.length ? a[i] : 0) ^ b[i];
    }
    return diff == 0;
  }

  /// Records a wrong PIN from [ip]. Returns true when this failure started a
  /// global pause; the caller should then replace the PIN, since someone is
  /// guessing it.
  bool recordFailedAttempt(String ip) {
    final now = _now();
    final failures = (_failedAttempts[ip] ?? 0) + 1;
    _failedAttempts[ip] = failures;
    if (failures >= maxFailedAttemptsPerIp && !_blockedIPs.containsKey(ip)) {
      final earlier = _blockCounts[ip] ?? 0;
      _blockedIPs[ip] = now.add(_doubled(ipBlockDuration, earlier));
      _blockCounts[ip] = earlier + 1;
    }

    _recentFailures.addLast(now);
    while (_recentFailures.isNotEmpty &&
        now.difference(_recentFailures.first) > globalFailureWindow) {
      _recentFailures.removeFirst();
    }
    _failuresSincePause++;
    if (_recentFailures.length > maxGlobalFailures || _failuresSincePause >= maxFailuresBetweenPauses) {
      _pauseDuration = _doubled(globalPauseDuration, _pauseCount++);
      _globalPauseUntil = now.add(_pauseDuration);
      _recentFailures.clear();
      _failuresSincePause = 0;
      return true;
    }
    return false;
  }

  void recordSuccessfulAuth(String ip) {
    _failedAttempts.remove(ip);
    _blockedIPs.remove(ip);
    _blockCounts.remove(ip);
  }

  int getFailedAttempts(String ip) {
    return _failedAttempts[ip] ?? 0;
  }

  void reset() {
    _failedAttempts.clear();
    _blockedIPs.clear();
    _blockCounts.clear();
    _pending.clear();
    _pendingTotal = 0;
    _recentFailures.clear();
    _globalPauseUntil = null;
    _failuresSincePause = 0;
    _pauseCount = 0;
    _pauseDuration = Duration.zero;
  }
}
