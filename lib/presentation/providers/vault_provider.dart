import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/services/vault_service.dart';

/// Whether this phone can unlock the vault with a fingerprint.
enum BiometricStatus {
  /// A strong biometric is enrolled and can be used.
  ready,

  /// The hardware is there, but no fingerprint is saved on the phone yet.
  noneEnrolled,

  /// No strong biometric hardware (weak face unlock does not count).
  unsupported,
}

/// How a fingerprint unlock attempt ended.
enum BiometricUnlockResult {
  ok,

  /// Closed by the user or the system; the PIN pad is still there.
  cancelled,

  /// A fingerprint was added to the phone since fingerprint unlock was
  /// switched on, or its key is gone: the PIN is needed before fingerprints
  /// count again.
  invalidated,

  /// Android stopped accepting fingerprints for a while after failed tries.
  lockout,

  /// The sensor is unavailable, or no fingerprint is enrolled any more.
  unavailable,

  error,
}

/// How asking for the phone's own PIN, pattern or password ended.
enum ScreenLockResult {
  ok,
  cancelled,

  /// The phone has no screen lock.
  none,

  /// Before Android 11 the question cannot leave out fingerprints and faces, so
  /// it is not asked while there are any on the phone.
  biometricsOnPhone,

  error,
}

/// The vault: an app PIN as the "registration", fingerprints as a convenience
/// on top. Fingerprint unlock goes through a Keystore key that Android destroys
/// when another fingerprint is enrolled, so a newly added finger never opens
/// the vault until the PIN has been entered.
///
/// Installs from before the PIN existed may still have the old biometric-only
/// lock switched on ([SettingsProvider.biometricLockEnabled]); that keeps
/// working, and the lock screen invites those users to create a PIN.
class VaultProvider extends ChangeNotifier {
  VaultProvider({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.example.notification_keeper/notifications');

  final MethodChannel _channel;
  VaultService? _service;
  SharedPreferences? _prefs;
  bool _biometricEnabled = false;
  bool _enrollmentTrip = false;

  static const _kBiometric = 'vaultBiometricEnabled';
  static const _kRelockSeconds = 'vaultRelockSeconds';

  /// Not zero: glancing at another app to type a captured code, or picking a
  /// backup file, briefly backgrounds this one, and a PIN on every return
  /// would make the app hostile to its own core use case.
  static const Duration defaultRelockAfter = Duration(seconds: 30);

  /// What there is to choose from. Zero is for who wants the PIN every time.
  static const List<Duration> relockChoices = [
    Duration.zero,
    defaultRelockAfter,
    Duration(minutes: 1),
    Duration(minutes: 5),
  ];

  /// Whether the lock is over the app right now. The lock itself
  /// (VaultLockScreen) keeps this up to date, and closes when it is set.
  final ValueNotifier<bool> locked = ValueNotifier(false);

  /// Whether the lock has the screen, or what follows it: a new PIN after
  /// "forgot PIN". What an alert was tapped for is shown once that is over.
  final ValueNotifier<bool> inFront = ValueNotifier(false);

  void lockNow() => locked.value = true;

  /// How long the app may be out of sight before the vault locks again.
  Duration get relockAfter {
    final seconds = _prefs?.getInt(_kRelockSeconds);
    return seconds == null ? defaultRelockAfter : Duration(seconds: seconds);
  }

  Future<void> setRelockAfter(Duration after) async {
    await _prefs?.setInt(_kRelockSeconds, after.inSeconds);
    notifyListeners();
  }

  bool get isLoaded => _service != null;
  bool get hasPin => _service?.hasPin ?? false;

  /// Biometric unlock is only ever offered on top of a PIN.
  bool get biometricEnabled => hasPin && _biometricEnabled;

  /// When a wrong PIN was entered, the last one first.
  List<DateTime> get failures => _service?.failures ?? const [];

  /// Those since the vault was last opened, once.
  Future<List<DateTime>> takeNewFailures() async => await _service?.takeNewFailures() ?? const [];

  /// How long until the PIN may be tried again, or null when it may be now.
  Future<Duration?> lockoutRemaining() async => _service?.lockoutRemaining();

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _service = VaultService(_prefs!, uptime: uptime);
    _biometricEnabled = _prefs!.getBool(_kBiometric) ?? false;
    notifyListeners();
  }

  Future<Uptime> uptime() async {
    final uptime = await _invoke<Map<Object?, Object?>>('uptime');
    // Android always has an answer. Without one the clock has to do.
    if (uptime == null) return (start: 0, on: Duration(milliseconds: DateTime.now().millisecondsSinceEpoch));
    return (start: uptime['start']! as int, on: Duration(milliseconds: uptime['on']! as int));
  }

  VaultService get _vault {
    final service = _service;
    if (service == null) throw StateError('VaultProvider.load() has not run');
    return service;
  }

  /// Creates the PIN (or replaces it after "forgot PIN" / "change PIN").
  Future<void> setPin(String pin) async {
    await _vault.setPin(pin);
    notifyListeners();
  }

  Future<PinCheck> verifyPin(String pin) async {
    final check = await _vault.verifyPin(pin);
    notifyListeners();
    return check;
  }

  /// Turns the vault off entirely: PIN, biometric unlock and the tripwire.
  Future<void> disable() async {
    await _vault.clearPin();
    await disableBiometric();
  }

  /// Switches fingerprint unlock on by creating its key. False when the phone
  /// cannot hold the key yet - usually because no fingerprint is enrolled.
  Future<bool> enableBiometric() async {
    final ok = await _invoke<bool>('biometricGuardCreate') ?? false;
    if (ok) {
      _biometricEnabled = true;
      await _prefs?.setBool(_kBiometric, true);
      notifyListeners();
    }
    return ok;
  }

  Future<void> disableBiometric() async {
    _biometricEnabled = false;
    await _prefs?.setBool(_kBiometric, false);
    await _invoke<bool>('biometricGuardDelete');
    notifyListeners();
  }

  Future<BiometricStatus> biometricStatus() async {
    switch (await _invoke<String>('biometricStatus')) {
      case 'ready':
        return BiometricStatus.ready;
      case 'none_enrolled':
        return BiometricStatus.noneEnrolled;
      default:
        return BiometricStatus.unsupported;
    }
  }

  /// Shows Android's fingerprint prompt, bound to the vault's key.
  Future<BiometricUnlockResult> unlockWithBiometrics({
    required String title,
    String? subtitle,
    required String cancelLabel,
  }) async {
    final outcome = await _invoke<String>('biometricUnlock', {
      'title': title,
      'subtitle': subtitle,
      'cancel': cancelLabel,
    });
    switch (outcome) {
      case 'ok':
        // A fingerprint that was on the phone when fingerprint unlock was set
        // up proves it is the owner, just as the right PIN does.
        await _vault.resetAttempts();
        return BiometricUnlockResult.ok;
      case 'cancelled':
        return BiometricUnlockResult.cancelled;
      case 'invalidated':
        return BiometricUnlockResult.invalidated;
      case 'lockout':
        return BiometricUnlockResult.lockout;
      case 'unavailable':
        return BiometricUnlockResult.unavailable;
      default:
        return BiometricUnlockResult.error;
    }
  }

  /// Asks for the phone's own PIN, pattern or password. No fingerprint or face
  /// will do: it may be one that the vault itself refuses.
  Future<ScreenLockResult> confirmScreenLock({required String title}) async =>
      switch (await _invoke<String>('confirmScreenLock', {'title': title})) {
        'ok' => ScreenLockResult.ok,
        'cancelled' => ScreenLockResult.cancelled,
        'none' => ScreenLockResult.none,
        'biometrics' => ScreenLockResult.biometricsOnPhone,
        _ => ScreenLockResult.error,
      };

  /// Tells Android the vault is on or off: while on, the app switcher's
  /// thumbnail (Android 13+) and the home screen widget show nothing of the
  /// archive.
  Future<void> syncVaultState(bool on) async {
    await _invoke<bool>('syncVaultState', {'on': on});
  }

  /// Sends the user to Android's own "add a fingerprint" screen.
  Future<bool> openEnrollment() async {
    _enrollmentTrip = true;
    final opened = await _invoke<bool>('openBiometricEnrollment') ?? false;
    if (!opened) _enrollmentTrip = false;
    return opened;
  }

  /// Whether the app is coming back from a trip to Android's fingerprint
  /// settings that it started itself. Answers true once per trip.
  bool takeEnrollmentTrip() {
    final trip = _enrollmentTrip;
    _enrollmentTrip = false;
    return trip;
  }

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      debugPrint('Vault call $method failed: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
