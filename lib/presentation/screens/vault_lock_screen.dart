import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';
import '../../data/services/vault_service.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../providers/vault_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/art.dart';
import '../widgets/pin_pad.dart';
import 'vault_setup_screen.dart';

/// The vault's lock, laid over the whole app while the vault is on.
///
/// It sits in [MaterialApp.builder], above the app's navigator, so it covers
/// every screen, sheet and dialog that is open - a photo left open in the
/// viewer stays hidden too. The navigator stays alive underneath, so unlocking
/// returns to exactly where you were.
///
/// With a vault PIN: a PIN pad, plus fingerprint unlock when it is switched
/// on. Without one (installs from before the PIN existed, still on the old
/// biometric-only lock) it unlocks through Android's own prompt and then
/// offers, once, to add a PIN.
///
/// The app locks when it starts, again after [VaultProvider.relockAfter] in the
/// background, and at once with [VaultProvider.lockNow]. Switching the vault on
/// does not lock you out of the screen you are on.
class VaultLockScreen extends StatefulWidget {
  /// The app's navigator, as handed to [MaterialApp.builder].
  final Widget child;

  /// Where screens opened from the lock go (a new PIN after "forgot PIN"),
  /// once the lock is out of the way.
  final GlobalKey<NavigatorState> navigatorKey;

  const VaultLockScreen({super.key, required this.child, required this.navigatorKey});

  static const Duration defaultRelockAfter = VaultProvider.defaultRelockAfter;

  /// The allowance for a trip to Android's fingerprint settings that the app
  /// itself started: adding a finger takes longer than [defaultRelockAfter], and
  /// coming back to a PIN pad halfway through setting up fingerprint unlock
  /// would be absurd.
  static const Duration enrollmentTripAllowance = Duration(minutes: 10);

  /// Whether an app that went to the background at [since] must unlock again
  /// now. Split out so the timing rule can be tested on its own. A null [since]
  /// means it was never backgrounded while unlocked.
  static bool shouldRelock(DateTime? since, DateTime now, {Duration after = defaultRelockAfter}) {
    if (since == null) return false;
    final away = now.difference(since);
    return away.isNegative || away >= after;
  }

  @override
  State<VaultLockScreen> createState() => _VaultLockScreenState();
}

/// Back on the lock leaves the app. The navigator underneath must not get it: it
/// would close a screen that nobody can see.
///
/// Observers are asked in turn, so this one has to be there before [runApp] adds
/// the navigator's. Where Android goes back by itself (see
/// [_VaultLockScreenState._letGoBack]), it does not come to that.
class LockedBack with WidgetsBindingObserver {
  final VaultProvider vault;

  LockedBack(this.vault);

  @override
  Future<bool> didPopRoute() async {
    if (!vault.locked.value) return false;
    await SystemNavigator.pop();
    return true;
  }
}

class _VaultLockScreenState extends State<VaultLockScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  /// The padlock opens and the lock fades, over an app that can be used already.
  late final AnimationController _opening;

  /// How often the vault has been locked: every time with an empty PIN pad.
  int _lockCount = 0;

  final LocalAuthentication _auth = LocalAuthentication();

  /// The PIN pad (or the old prompt) is showing.
  late bool _locked;

  DateTime? _backgroundedAt;

  /// How long the phone had been on when the app went out of sight.
  Future<Uptime>? _uptimeThen;

  /// What the owner has to deal with once the lock is open (see [_unlock]).
  Future<void>? _first;

  /// Left the app while the lock was showing; ask for the fingerprint again
  /// on the way back, since leaving cancels Android's prompt.
  bool _leftWhileLocked = false;

  bool _busy = false;
  String? _error;
  int _errorSignal = 0;

  /// Why "forgot PIN" could not go ahead. Shown apart from the PIN error line,
  /// which a running lockout countdown occupies.
  String? _forgotProblem;
  Timer? _lockoutTicker;
  Duration? _lockoutLeft;

  /// The fingerprints on the phone changed since fingerprint unlock was set up:
  /// fingerprints are refused until the PIN is entered.
  bool _biometricSuspended = false;
  bool _offeredUpgrade = false;
  bool? _vaultStateSent;

  bool get _vaultOn {
    return context.read<VaultProvider>().hasPin || context.read<SettingsProvider>().biometricLockEnabled;
  }

  /// Tells the rest of the app whether it can be seen, and is told to lock.
  late final ValueNotifier<bool> _lockState = context.read<VaultProvider>().locked;
  late final ValueNotifier<bool> _inFront = context.read<VaultProvider>().inFront;

  /// The app has a screen open that Back closes.
  bool _canGoBack = false;

  @override
  void initState() {
    super.initState();
    _opening = AnimationController(vsync: this, duration: const Duration(milliseconds: 480), value: 1);
    WidgetsBinding.instance.addObserver(this);
    _inFront.value = _lockState.value = _locked = _vaultOn;
    _lockState.addListener(_lockRequested);
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _onLocked());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lockState.removeListener(_lockRequested);
    _lockoutTicker?.cancel();
    _opening.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (!_vaultOn) return;

    if (_locked) {
      // Android's own prompts briefly background the app; only a real trip
      // away (and no prompt in flight) asks for the fingerprint again.
      if (state == AppLifecycleState.paused) _leftWhileLocked = true;
      if (state == AppLifecycleState.resumed && _leftWhileLocked) {
        _leftWhileLocked = false;
        _promptBiometricIfReady();
      }
      return;
    }

    // No frames are drawn while the app is hidden, and coming back delivers
    // "resumed" before the first new one: the lock is in place before
    // anything is drawn again.
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (_backgroundedAt == null) {
          _backgroundedAt = DateTime.now();
          _uptimeThen = context.read<VaultProvider>().uptime();
        }
        break;
      case AppLifecycleState.resumed:
        final since = _backgroundedAt;
        _backgroundedAt = null;
        final enrolling = context.read<VaultProvider>().takeEnrollmentTrip();
        final allowance =
            enrolling ? VaultLockScreen.enrollmentTripAllowance : context.read<VaultProvider>().relockAfter;
        if (VaultLockScreen.shouldRelock(since, DateTime.now(), after: allowance)) {
          _lock();
        } else if (_uptimeThen case final then? when since != null) {
          _relockByUptime(then, allowance);
        }
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  /// The phone's clock can be set back meanwhile, by just as long as the app was
  /// away. How long the phone has been on cannot. Android has to be asked for
  /// that, so it comes second.
  Future<void> _relockByUptime(Future<Uptime> then, Duration allowance) async {
    final vault = context.read<VaultProvider>();
    final before = await then;
    final now = await vault.uptime();
    if (!mounted || _locked || !_vaultOn) return;
    if (now.start != before.start || now.on - before.on >= allowance) _lock();
  }

  void _lock({bool prompt = true}) {
    setState(() {
      _locked = true;
      _lockCount++;
      _error = null;
    });
    _opening.value = 1;
    _inFront.value = _lockState.value = true;
    _letGoBack();
    WidgetsBinding.instance.addPostFrameCallback((_) => _onLocked(prompt: prompt));
  }

  /// "Lock now". Android's fingerprint prompt stays away until it is asked for:
  /// whoever has just locked the vault does not want it open again.
  void _lockRequested() {
    if (_lockState.value && !_locked && _vaultOn) _lock(prompt: false);
  }

  /// Back goes to the app's navigator only while the app can be seen. On the
  /// lock it is Android's, which leaves the app: from Android 13 on, a swipe
  /// back would otherwise go to every open screen, seen or not.
  void _letGoBack() => SystemNavigator.setFrameworkHandlesBack(_canGoBack && !_locked);

  bool _onNavigation(NavigationNotification notification) {
    _canGoBack = notification.canHandlePop;
    return _locked;
  }

  /// [first] is what the owner has to deal with before anything else. An alert
  /// they came from waits for it, also when the vault locks again meanwhile. Then
  /// it is still open, and not opened once more.
  Future<void> _unlock({Future<void> Function()? first}) async {
    unawaited(HapticFeedback.mediumImpact());
    _lockoutTicker?.cancel();
    setState(() {
      _locked = false;
      _error = null;
      _forgotProblem = null;
      _lockoutLeft = null;
    });
    if (!MediaQuery.disableAnimationsOf(context)) {
      unawaited(_opening.forward(from: 0).then((_) {
        if (mounted) setState(() {});
      }));
    }
    _lockState.value = false;
    _letGoBack();
    if (first != null) _first ??= first().whenComplete(() => _first = null);
    await _first;
    if (!mounted || _locked) return;
    _inFront.value = false;
    await _tellOfFailures();
  }

  /// Somebody tried to get in while the owner was away. Said once, calmly; the
  /// times are in Settings.
  Future<void> _tellOfFailures() async {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final failures = await context.read<VaultProvider>().takeNewFailures();
    if (failures.isEmpty || !mounted || _locked) return;
    _snack(l10n.vaultWrongPins(failures.length, DateFormat.MMMd(locale).add_Hm().format(failures.first)));
  }

  Future<void> _onLocked({bool prompt = true}) async {
    if (!mounted) return;
    final vault = context.read<VaultProvider>();
    unawaited(_followLockout());
    if (!prompt) return;
    if (!vault.hasPin) return _legacyUnlock();
    _promptBiometricIfReady();
  }

  void _promptBiometricIfReady() {
    if (!mounted || !_locked || _busy) return;
    final vault = context.read<VaultProvider>();
    // Fingerprints stay usable through a PIN lockout: only the owner's own
    // fingers can pass, so there is nothing to slow down.
    if (vault.biometricEnabled && !_biometricSuspended) _biometricUnlock();
  }

  Future<void> _biometricUnlock() async {
    if (_busy || !_locked) return;
    final l10n = AppLocalizations.of(context)!;
    final vault = context.read<VaultProvider>();
    setState(() => _busy = true);
    final result = await vault.unlockWithBiometrics(
      title: l10n.vaultBiometricReason,
      cancelLabel: l10n.vaultUsePin,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result == BiometricUnlockResult.invalidated) _biometricSuspended = true;
      if (result == BiometricUnlockResult.lockout) _error = l10n.vaultFingerprintLockedOut;
    });
    if (result == BiometricUnlockResult.ok) unawaited(_unlock());
  }

  Future<void> _legacyUnlock() async {
    if (_busy || !_locked) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    var ok = false;
    try {
      ok = await _auth.authenticate(localizedReason: l10n.biometricAuthReason);
    } on LocalAuthException catch (e) {
      if (mounted) setState(() => _error = _authProblem(l10n, e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!ok || !mounted) return;
    unawaited(_unlock(first: () async {
      await WidgetsBinding.instance.endOfFrame;
      await _offerPinUpgrade();
    }));
  }

  Future<void> _submitPin(String pin) async {
    if (!_locked) return;
    final l10n = AppLocalizations.of(context)!;
    final vault = context.read<VaultProvider>();
    setState(() {
      _busy = true;
      _forgotProblem = null;
    });
    final check = await vault.verifyPin(pin);
    if (!mounted) return;

    switch (check.result) {
      case PinCheckResult.ok:
        if (_biometricSuspended && vault.biometricEnabled) {
          // The PIN proves it is the owner: let the fingerprints that are on
          // the phone now unlock the vault from here on.
          if (!await vault.enableBiometric()) await vault.disableBiometric();
          _biometricSuspended = false;
        }
        if (!mounted) return;
        setState(() => _busy = false);
        unawaited(_unlock());
        break;
      case PinCheckResult.wrong:
        setState(() {
          _busy = false;
          _error = l10n.vaultWrongPin(check.attemptsLeft);
          _errorSignal++;
        });
        break;
      case PinCheckResult.lockedOut:
        setState(() {
          _busy = false;
          _errorSignal++;
          _lockoutLeft = check.retryIn;
        });
        unawaited(_followLockout());
        break;
    }
  }

  /// Counts a lockout down. The vault is asked every time: the phone's clock
  /// can be set meanwhile, and a timer stands still while the phone sleeps.
  Future<void> _followLockout() async {
    final left = await context.read<VaultProvider>().lockoutRemaining();
    if (!mounted || !_locked) return;
    _lockoutTicker?.cancel();
    if (left != _lockoutLeft) {
      setState(() {
        _lockoutLeft = left;
        if (left == null) _error = null;
      });
    }
    if (left != null) _lockoutTicker = Timer(const Duration(seconds: 1), _followLockout);
  }

  Future<void> _forgotPin() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _forgotProblem = null;
    });
    // The phone's screen lock proves ownership. The trade-off - the vault is
    // then only as strong as that screen lock - is stated in Settings.
    final result = await context.read<VaultProvider>().confirmScreenLock(title: l10n.vaultForgotPinReason);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _forgotProblem = switch (result) {
        ScreenLockResult.ok || ScreenLockResult.cancelled => null,
        ScreenLockResult.none => l10n.vaultForgotNeedsScreenLock,
        ScreenLockResult.biometricsOnPhone => l10n.vaultForgotBiometricsOnPhone,
        ScreenLockResult.error => l10n.biometricAuthCancelled,
      };
    });
    if (result != ScreenLockResult.ok) return;

    // Let them in, then ask for a new PIN. Backing out keeps the old one, so
    // the vault is never switched off by accident.
    unawaited(_unlock(first: () async {
      final navigator = widget.navigatorKey.currentState;
      if (navigator == null) return;
      final changed = await VaultSetupScreen.open(navigator.context, mode: VaultSetupMode.reset);
      if (changed == true && mounted) _snack(l10n.vaultPinChanged);
    }));
  }

  Future<void> _offerPinUpgrade() async {
    final navigatorContext = widget.navigatorKey.currentContext;
    if (_offeredUpgrade || !mounted || navigatorContext == null) return;
    _offeredUpgrade = true;
    final l10n = AppLocalizations.of(context)!;
    final add = await showDialog<bool>(
      context: navigatorContext,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultUpgradeTitle),
        content: Text(l10n.vaultUpgradeBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.laterAction)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.vaultContinue)),
        ],
      ),
    );
    if (add != true || !mounted || !navigatorContext.mounted) return;
    final created = await VaultSetupScreen.open(navigatorContext);
    if (created == true && mounted) {
      // The PIN replaces the old biometric-only lock.
      await context.read<SettingsProvider>().setBiometricLockEnabled(false);
      _snack(l10n.vaultSetupDone);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
  }

  /// What to tell the user when Android's own prompt could not confirm them.
  /// Cancelling needs no message: the lock is still there to try again.
  static String? _authProblem(AppLocalizations l10n, LocalAuthExceptionCode code) {
    switch (code) {
      case LocalAuthExceptionCode.userCanceled:
      case LocalAuthExceptionCode.systemCanceled:
      case LocalAuthExceptionCode.timeout:
      case LocalAuthExceptionCode.authInProgress:
      case LocalAuthExceptionCode.userRequestedFallback:
        return null;
      case LocalAuthExceptionCode.noCredentialsSet:
      case LocalAuthExceptionCode.noBiometricsEnrolled:
        return l10n.biometricNotEnrolled;
      case LocalAuthExceptionCode.temporaryLockout:
      case LocalAuthExceptionCode.biometricLockout:
        return l10n.biometricLockedOut;
      case LocalAuthExceptionCode.noBiometricHardware:
      case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
        return l10n.biometricNotAvailable;
      default:
        return l10n.biometricAuthCancelled;
    }
  }

  /// Hides the archive from the app switcher's thumbnail and the home screen
  /// widget while the vault is on.
  void _syncVaultState(bool vaultOn) {
    if (_vaultStateSent == vaultOn) return;
    _vaultStateSent = vaultOn;
    context.read<VaultProvider>().syncVaultState(vaultOn);
  }

  @override
  Widget build(BuildContext context) {
    final vault = context.watch<VaultProvider>();
    final legacyLock = context.select<SettingsProvider, bool>((s) => s.biometricLockEnabled);
    final vaultOn = vault.hasPin || legacyLock;
    _syncVaultState(vaultOn);
    final locked = vaultOn && _locked;

    return Stack(
      fit: StackFit.expand,
      children: [
        // The app itself: kept alive while locked, but not painted, not
        // reachable by touch or screen readers, not animating, and without
        // focus - so a keyboard left open cannot type into it.
        Offstage(
          offstage: locked,
          child: TickerMode(
            enabled: !locked,
            child: ExcludeFocus(
              excluding: locked,
              child: NotificationListener<NavigationNotification>(onNotification: _onNavigation, child: widget.child),
            ),
          ),
        ),
        if (locked || (vaultOn && _opening.isAnimating))
          _Leaving(
            key: ValueKey(_lockCount),
            leaving: !locked,
            progress: _opening,
            child: _LockLayer(
              child: vault.hasPin
                ? _PinLock(
                    opening: locked ? const AlwaysStoppedAnimation(0) : _opening,
                    busy: _busy,
                    error: _lockoutLeft != null
                        ? AppLocalizations.of(context)!.vaultLockedOut(formatLockoutTime(_lockoutLeft!))
                        : _error,
                    errorSignal: _errorSignal,
                    lockedOut: _lockoutLeft != null,
                    biometricSuspended: _biometricSuspended && vault.biometricEnabled,
                    forgotProblem: _forgotProblem,
                    onSubmit: _submitPin,
                    onBiometric: vault.biometricEnabled && !_biometricSuspended ? _biometricUnlock : null,
                    onForgot: _forgotPin,
                  )
                : _LegacyLock(
                    opening: locked ? const AlwaysStoppedAnimation(0) : _opening,
                    busy: _busy,
                    error: _error,
                    onUnlock: _legacyUnlock,
                  ),
            ),
          ),
      ],
    );
  }
}

/// The lock on its way out. It is only a picture by then: touches, the keyboard
/// and screen readers are with the app underneath.
class _Leaving extends StatelessWidget {
  final bool leaving;
  final Animation<double> progress;
  final Widget child;

  const _Leaving({super.key, required this.leaving, required this.progress, required this.child});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: leaving,
      child: ExcludeSemantics(
        excluding: leaving,
        child: ExcludeFocus(
          excluding: leaving,
          child: FadeTransition(
            opacity: leaving
                ? CurvedAnimation(parent: progress, curve: const Interval(0.4, 1)).drive(Tween(begin: 1, end: 0))
                : const AlwaysStoppedAnimation(1),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The full-screen backdrop the lock is drawn on. A plain [Material] rather
/// than a Scaffold: it sits outside the app's navigator, and must not pick up
/// the app's snack bars.
class _LockLayer extends StatelessWidget {
  final Widget child;

  const _LockLayer({required this.child});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.surface,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _PinLock extends StatelessWidget {
  final Animation<double> opening;
  final bool busy;
  final String? error;
  final int errorSignal;
  final bool lockedOut;
  final bool biometricSuspended;
  final String? forgotProblem;
  final ValueChanged<String> onSubmit;
  final VoidCallback? onBiometric;
  final VoidCallback onForgot;

  const _PinLock({
    required this.opening,
    required this.busy,
    required this.error,
    required this.errorSignal,
    required this.lockedOut,
    required this.biometricSuspended,
    required this.forgotProblem,
    required this.onSubmit,
    required this.onBiometric,
    required this.onForgot,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Smaller where the PIN pad needs the height.
        LockArt(opening: opening, size: MediaQuery.sizeOf(context).height < 700 ? 48 : 128),
        const SizedBox(height: 8),
        if (biometricSuspended) ...[
          _Notice(text: l10n.vaultBiometricChanged),
          const SizedBox(height: 16),
        ],
        if (forgotProblem != null) ...[
          _Notice(icon: Icons.lock_reset_rounded, text: forgotProblem!),
          const SizedBox(height: 16),
        ],
        PinPad(
          title: l10n.vaultLockedTitle,
          subtitle: l10n.vaultEnterPin,
          submitLabel: l10n.vaultUnlock,
          deleteLabel: l10n.deleteDigit,
          biometricLabel: l10n.vaultUseFingerprint,
          enabled: !busy && !lockedOut,
          errorText: error,
          errorSignal: errorSignal,
          onSubmit: onSubmit,
          onBiometric: onBiometric,
          footer: TextButton(
            onPressed: busy ? null : onForgot,
            child: Text(l10n.vaultForgotPin),
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;
  final IconData icon;

  const _Notice({required this.text, this.icon = Icons.fingerprint_rounded});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.tokens.recalled.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.tokens.recalled.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.tokens.recalled),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: context.tokens.recalled, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

/// The pre-PIN lock: one button that raises Android's own prompt.
class _LegacyLock extends StatelessWidget {
  final Animation<double> opening;
  final bool busy;
  final String? error;
  final VoidCallback onUnlock;

  const _LegacyLock({required this.opening, required this.busy, required this.error, required this.onUnlock});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LockArt(opening: opening, size: 160),
        const SizedBox(height: 24),
        Text(l10n.lockedTitle,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 4)),
        const SizedBox(height: 12),
        Text(
          error ?? l10n.archiveProtectedMessage,
          textAlign: TextAlign.center,
          style: TextStyle(color: error == null ? context.colors.onSurfaceVariant : context.colors.error),
        ),
        const SizedBox(height: 32),
        if (busy)
          const CircularProgressIndicator()
        else
          FilledButton.icon(
            onPressed: onUnlock,
            icon: const Icon(Icons.fingerprint_rounded),
            label: Text(l10n.tapToUnlock),
          ),
      ],
    );
  }
}
