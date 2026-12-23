import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:pointycastle/export.dart' as pc;
import 'package:shared_preferences/shared_preferences.dart';

/// Outcome of a PIN check.
enum PinCheckResult { ok, wrong, lockedOut }

class PinCheck {
  final PinCheckResult result;

  /// While locked out: how long until the next attempt is allowed.
  final Duration? retryIn;

  /// Wrong attempts still allowed before the next lockout starts.
  final int attemptsLeft;

  const PinCheck(this.result, {this.retryIn, this.attemptsLeft = 0});

  bool get isOk => result == PinCheckResult.ok;
}

/// How long the phone has been on, and which start of it that is. Unlike its
/// clock, nobody can set this.
typedef Uptime = ({int start, Duration on});

/// The vault PIN: the app's own secret, created when the vault is set up.
///
/// Android does not let apps enrol or store fingerprints - those live in
/// secure hardware and an app only ever learns "a fingerprint enrolled on this
/// phone matched". So the vault's "registration" is this PIN, and biometrics
/// are a convenience on top of it.
///
/// The PIN is never stored, only a salted PBKDF2-HMAC-SHA256 hash. A 4-8 digit
/// PIN is a small keyspace, so hashing alone cannot make it strong against
/// someone who has extracted the app's private storage (which needs root); the
/// real protection against guessing is the attempt limit below, which survives
/// restarts because it is persisted.
///
/// The vault is an access lock for the app. The archive itself sits in
/// Android's app-private storage and is not separately encrypted.
class VaultService {
  VaultService(this._prefs, {required Future<Uptime> Function() uptime}) : _uptime = uptime;

  final SharedPreferences _prefs;
  final Future<Uptime> Function() _uptime;

  static const int minPinLength = 4;
  static const int maxPinLength = 8;

  /// Enough to cost a guesser real work, low enough that unlocking stays well
  /// under half a second on a mid-range phone (PBKDF2 here is pure Dart).
  static const int pbkdf2Iterations = 30000;

  /// Wrong attempts allowed before the first lockout.
  static const int freeAttempts = 5;

  /// Lockout after each further wrong attempt, escalating, capped at the last.
  static const List<Duration> lockoutSteps = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(hours: 1),
  ];

  static const _kHash = 'vaultPinHash';
  static const _kSalt = 'vaultPinSalt';
  static const _kIterations = 'vaultPinIterations';
  static const _kFailed = 'vaultFailedAttempts';

  // A lockout: how long it is, and when it began in terms of [Uptime].
  static const _kLockout = 'vaultLockoutSeconds';
  static const _kLockoutStart = 'vaultLockoutStart';
  static const _kLockoutFrom = 'vaultLockoutFrom';

  // When a wrong PIN was entered, in ms, and when the owner was last told.
  static const _kFailures = 'vaultFailures';
  static const _kFailuresSeen = 'vaultFailuresSeen';
  static const maxFailures = 20;

  /// When a wrong PIN was entered, the last one first.
  List<DateTime> get failures => [
        for (final at in (_prefs.getStringList(_kFailures) ?? const <String>[]).reversed)
          DateTime.fromMillisecondsSinceEpoch(int.parse(at)),
      ];

  Future<void> _recordFailure() async {
    final at = [...?_prefs.getStringList(_kFailures), '${DateTime.now().millisecondsSinceEpoch}'];
    await _prefs.setStringList(_kFailures, at.length > maxFailures ? at.sublist(at.length - maxFailures) : at);
  }

  /// The wrong tries since the vault was last opened, once. Those of the last
  /// minute are the owner's own, who has just opened it.
  Future<List<DateTime>> takeNewFailures({DateTime? now}) async {
    final until = now ?? DateTime.now();
    final since = _prefs.getInt(_kFailuresSeen) ?? 0;
    await _prefs.setInt(_kFailuresSeen, until.millisecondsSinceEpoch);
    return [
      for (final at in failures)
        if (at.millisecondsSinceEpoch > since && until.difference(at) > const Duration(minutes: 1)) at,
    ];
  }

  bool get hasPin => _prefs.getString(_kHash) != null;

  int get failedAttempts => _prefs.getInt(_kFailed) ?? 0;

  static bool isValidPin(String pin) =>
      pin.length >= minPinLength &&
      pin.length <= maxPinLength &&
      RegExp(r'^\d+$').hasMatch(pin);

  /// Stores a new PIN (replacing any previous one) and clears the lockout.
  Future<void> setPin(String pin) async {
    if (!isValidPin(pin)) {
      throw ArgumentError('A vault PIN is $minPinLength-$maxPinLength digits');
    }
    final salt = _randomBytes(16);
    final hash = await _hash(pin, salt, pbkdf2Iterations);
    await _prefs.setString(_kHash, base64Encode(hash));
    await _prefs.setString(_kSalt, base64Encode(salt));
    await _prefs.setInt(_kIterations, pbkdf2Iterations);
    await resetAttempts();
  }

  /// Checks a PIN, enforcing the attempt limit.
  Future<PinCheck> verifyPin(String pin) async {
    final wait = await lockoutRemaining();
    if (wait != null) return PinCheck(PinCheckResult.lockedOut, retryIn: wait);

    final storedHash = _prefs.getString(_kHash);
    final storedSalt = _prefs.getString(_kSalt);
    if (storedHash == null || storedSalt == null) {
      return const PinCheck(PinCheckResult.wrong);
    }
    final iterations = _prefs.getInt(_kIterations) ?? pbkdf2Iterations;
    final candidate = await _hash(pin, base64Decode(storedSalt), iterations);

    if (_constantTimeEquals(candidate, base64Decode(storedHash))) {
      await resetAttempts();
      return const PinCheck(PinCheckResult.ok);
    }

    await _recordFailure();
    final failed = failedAttempts + 1;
    await _prefs.setInt(_kFailed, failed);
    if (failed >= freeAttempts) {
      final step = (failed - freeAttempts).clamp(0, lockoutSteps.length - 1);
      final lockout = lockoutSteps[step];
      await _lockOut(lockout, await _uptime());
      return PinCheck(PinCheckResult.lockedOut, retryIn: lockout);
    }
    return PinCheck(PinCheckResult.wrong, attemptsLeft: freeAttempts - failed);
  }

  Future<void> _lockOut(Duration lockout, Uptime now) async {
    await _prefs.setInt(_kLockout, lockout.inSeconds);
    await _prefs.setInt(_kLockoutStart, now.start);
    await _prefs.setInt(_kLockoutFrom, now.on.inMilliseconds);
  }

  Future<void> _endLockout() async {
    await _prefs.remove(_kLockout);
    await _prefs.remove(_kLockoutStart);
    await _prefs.remove(_kLockoutFrom);
  }

  /// Time left on the current lockout, or null when an attempt is allowed.
  ///
  /// Goes by how long the phone has been on: its clock can be set ahead by
  /// whoever is holding it. After a restart that says nothing about the time
  /// before, so a lockout begins again unless it was seen to be over.
  Future<Duration?> lockoutRemaining() async {
    final seconds = _prefs.getInt(_kLockout);
    if (seconds == null) return null;
    final lockout = Duration(seconds: seconds);
    final now = await _uptime();
    final passed = now.on - Duration(milliseconds: _prefs.getInt(_kLockoutFrom) ?? 0);
    if (now.start != _prefs.getInt(_kLockoutStart) || passed.isNegative) {
      await _lockOut(lockout, now);
      return lockout;
    }
    if (passed < lockout) return lockout - passed;
    await _endLockout();
    return null;
  }

  /// Removes the PIN (vault turned off, or reset after "forgot PIN").
  Future<void> clearPin() async {
    await _prefs.remove(_kHash);
    await _prefs.remove(_kSalt);
    await _prefs.remove(_kIterations);
    await _prefs.remove(_kFailures);
    await resetAttempts();
  }

  /// Clears the wrong-attempt count and any lockout - after the owner has
  /// proved who they are some other way.
  Future<void> resetAttempts() async {
    await _prefs.remove(_kFailed);
    await _endLockout();
  }

  static Uint8List _randomBytes(int n) {
    final random = Random.secure();
    return Uint8List.fromList(List<int>.generate(n, (_) => random.nextInt(256)));
  }

  /// PBKDF2 off the UI isolate, so the PIN pad keeps animating while it runs.
  static Future<Uint8List> _hash(String pin, Uint8List salt, int iterations) {
    return Isolate.run(() => pbkdf2(pin, salt, iterations));
  }

  static Uint8List pbkdf2(String pin, Uint8List salt, int iterations) {
    final derivator = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA256Digest(), 64))
      ..init(pc.Pbkdf2Parameters(salt, iterations, 32));
    return derivator.process(Uint8List.fromList(utf8.encode(pin)));
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
