import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/data/services/vault_service.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/settings_provider.dart';
import 'package:app/presentation/providers/vault_provider.dart';
import 'package:app/presentation/screens/vault_lock_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';

/// A vault with a known PIN and no fingerprint unlock, so the lock can be
/// driven without the platform channel or the PBKDF2 isolate (both covered
/// by their own tests).
class _FakeVault extends VaultProvider {
  _FakeVault({this.pin, this.relockAfter = VaultProvider.defaultRelockAfter});

  String? pin;
  int _wrong = 0;

  /// What a wrong PIN costs once there is one, second by second.
  List<Duration> lockout = [];

  @override
  final Duration relockAfter;

  /// How long the phone has been on, whatever its clock says.
  Duration on = const Duration(hours: 1);

  @override
  Future<Uptime> uptime() async => (start: 1, on: on);

  @override
  bool get hasPin => pin != null;

  @override
  bool get biometricEnabled => false;

  @override
  Future<Duration?> lockoutRemaining() async => lockout.isEmpty ? null : lockout.removeAt(0);

  @override
  Future<PinCheck> verifyPin(String candidate) async {
    if (candidate == pin) return const PinCheck(PinCheckResult.ok);
    if (lockout.isNotEmpty) return PinCheck(PinCheckResult.lockedOut, retryIn: lockout.first);
    _wrong++;
    return PinCheck(PinCheckResult.wrong, attemptsLeft: VaultService.freeAttempts - _wrong);
  }

  @override
  Future<void> syncVaultState(bool on) async {}

  /// How asking for the phone's own screen lock ends.
  ScreenLockResult screenLock = ScreenLockResult.ok;

  @override
  Future<ScreenLockResult> confirmScreenLock({required String title}) async => screenLock;

  void turnOn(String newPin) {
    pin = newPin;
    notifyListeners();
  }
}

void main() {
  final now = DateTime(2026, 9, 9, 12, 0, 0);

  group('VaultLockScreen.shouldRelock', () {
    test('never re-locks when the app was not backgrounded while unlocked', () {
      expect(VaultLockScreen.shouldRelock(null, now), false);
    });

    test('does not re-lock for a quick trip to another app', () {
      final since = now.subtract(const Duration(seconds: 5));
      expect(VaultLockScreen.shouldRelock(since, now), false);
    });

    test('does not re-lock one second before the grace period ends', () {
      final since = now.subtract(VaultLockScreen.defaultRelockAfter - const Duration(seconds: 1));
      expect(VaultLockScreen.shouldRelock(since, now), false);
    });

    test('re-locks exactly at the grace period boundary', () {
      final since = now.subtract(VaultLockScreen.defaultRelockAfter);
      expect(VaultLockScreen.shouldRelock(since, now), true);
    });

    test('re-locks after a long time away', () {
      final since = now.subtract(const Duration(hours: 8));
      expect(VaultLockScreen.shouldRelock(since, now), true);
    });

    test('re-locks when the clock was set back, which says nothing about the time away', () {
      final since = now.add(const Duration(hours: 1));
      expect(VaultLockScreen.shouldRelock(since, now), true);
      expect(VaultLockScreen.shouldRelock(since, now, after: Duration.zero), true);
    });

    test('the grace period is short enough to be a real lock, but long enough '
        'to survive switching apps to type a captured code', () {
      expect(VaultLockScreen.defaultRelockAfter.inSeconds, greaterThan(0));
      expect(VaultLockScreen.defaultRelockAfter.inMinutes, lessThanOrEqualTo(1));
    });

    test('a trip to fingerprint settings gets longer, but not forever', () {
      final since = now.subtract(const Duration(minutes: 3));
      expect(VaultLockScreen.shouldRelock(since, now, after: VaultLockScreen.enrollmentTripAllowance), false);
      expect(VaultLockScreen.enrollmentTripAllowance.inMinutes, lessThanOrEqualTo(15));
    });
  });

  group('The lock over the app', () {
    late GlobalKey<NavigatorState> navigatorKey;

    Future<void> pumpApp(WidgetTester tester, _FakeVault vault) async {
      navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<VaultProvider>.value(value: vault),
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          theme: AppTheme.lightTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, navigator) => VaultLockScreen(navigatorKey: navigatorKey, child: navigator!),
          home: const Scaffold(body: Text('Archive home')),
        ),
      ));
      await tester.pump();
    }

    Future<void> enterPin(WidgetTester tester, String pin) async {
      for (final digit in pin.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.tap(find.text('Unlock'));
      await tester.pump();
      await tester.pump();
    }

    Future<void> leaveAndComeBack(WidgetTester tester, {VoidCallback? meanwhile}) async {
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      meanwhile?.call();
      for (final state in const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
    }

    testWidgets('locks on start when the vault has a PIN', (tester) async {
      await pumpApp(tester, _FakeVault(pin: '1234'));
      expect(find.text('Vault locked'), findsOneWidget);
      expect(find.text('Archive home'), findsNothing);
    });

    testWidgets('stays out of the way while the vault is off', (tester) async {
      await pumpApp(tester, _FakeVault());
      expect(find.text('Archive home'), findsOneWidget);
      expect(find.text('Vault locked'), findsNothing);
    });

    testWidgets('the right PIN opens the app; a wrong one says how many tries are left', (tester) async {
      await pumpApp(tester, _FakeVault(pin: '1234'));

      await enterPin(tester, '9999');
      expect(find.text('Wrong PIN. 4 attempts left'), findsOneWidget);
      expect(find.text('Archive home'), findsNothing);

      for (var i = 0; i < 3; i++) {
        await enterPin(tester, '9999');
      }
      expect(find.text('Wrong PIN. 1 attempt left'), findsOneWidget);

      await enterPin(tester, '1234');
      expect(find.text('Archive home'), findsOneWidget);
      // The padlock opens over it, for half a second.
      await tester.pumpAndSettle();
      expect(find.text('Vault locked'), findsNothing);
    });

    testWidgets('"forgot PIN" takes the phone\'s screen lock, and no fingerprint instead', (tester) async {
      // The prompt that takes a fingerprint or a face as well would say yes.
      const anyFinger = MethodChannel('plugins.flutter.io/local_auth');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(anyFinger, (_) async => true);
      addTearDown(() => messenger.setMockMethodCallHandler(anyFinger, null));

      final vault = _FakeVault(pin: '1234');
      await pumpApp(tester, vault);
      for (final (result, says) in [
        (ScreenLockResult.cancelled, null),
        (ScreenLockResult.none, 'Resetting the PIN needs'),
        (ScreenLockResult.biometricsOnPhone, 'On this version of Android'),
        (ScreenLockResult.error, 'Authentication was cancelled or failed.'),
      ]) {
        vault.screenLock = result;
        await tester.ensureVisible(find.text('Forgot PIN?'));
        await tester.tap(find.text('Forgot PIN?'));
        await tester.pumpAndSettle();
        expect(find.text('Vault locked'), findsOneWidget, reason: '$result');
        expect(find.text('Archive home'), findsNothing, reason: '$result');
        if (says != null) expect(find.textContaining(says), findsOneWidget);
      }

      vault.screenLock = ScreenLockResult.ok;
      await tester.ensureVisible(find.text('Forgot PIN?'));
        await tester.tap(find.text('Forgot PIN?'));
      await tester.pumpAndSettle();
      expect(find.text('Vault locked'), findsNothing);
      expect(find.text('Choose a new PIN'), findsOneWidget);
    });

    testWidgets('counts a lockout down by what the vault says, then takes the PIN again', (tester) async {
      final vault = _FakeVault(pin: '1234');
      await pumpApp(tester, vault);
      vault.lockout = [for (var left = 3; left > 0; left--) Duration(seconds: left)];
      await enterPin(tester, '9999');
      expect(find.textContaining('0:03'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.textContaining('0:02'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.textContaining('0:01'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.textContaining('0:0'), findsNothing);
      await enterPin(tester, '1234');
      expect(find.text('Archive home'), findsOneWidget);
    });

    testWidgets('re-locking also hides a screen left open on top, and unlocking returns to it', (tester) async {
      await pumpApp(tester, _FakeVault(pin: '1234', relockAfter: Duration.zero));
      await enterPin(tester, '1234');

      unawaited(navigatorKey.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Recalled photo')),
      )));
      await tester.pumpAndSettle();
      expect(find.text('Recalled photo'), findsOneWidget);

      await leaveAndComeBack(tester);
      expect(find.text('Recalled photo'), findsNothing);
      expect(find.text('Vault locked'), findsOneWidget);

      await enterPin(tester, '1234');
      expect(find.text('Recalled photo'), findsOneWidget, reason: 'unlocking returns to the same screen');
    });

    testWidgets('Back on the lock leaves the app, and closes nothing under it', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('SystemNavigator')) calls.add('${call.method.split('.').last} ${call.arguments}');
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final vault = _FakeVault(pin: '1234');
      final back = LockedBack(vault);
      tester.binding.addObserver(back);
      addTearDown(() => tester.binding.removeObserver(back));

      await pumpApp(tester, vault);
      await enterPin(tester, '1234');
      unawaited(navigatorKey.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Recalled photo')),
      )));
      await tester.pumpAndSettle();
      calls.clear();

      vault.lockNow();
      await tester.pump();
      // From here on Android goes back by itself ...
      expect(calls, ['setFrameworkHandlesBack false']);
      // ... and an older one asks.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(calls.last, startsWith('pop'));

      await enterPin(tester, '1234');
      await tester.pumpAndSettle();
      expect(calls.last, 'setFrameworkHandlesBack true');
      expect(find.text('Recalled photo'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Archive home'), findsOneWidget);
    });

    testWidgets('a quick trip away does not ask for the PIN again', (tester) async {
      await pumpApp(tester, _FakeVault(pin: '1234'));
      await enterPin(tester, '1234');

      await leaveAndComeBack(tester);
      expect(find.text('Archive home'), findsOneWidget);
      // The padlock opens over it, for half a second.
      await tester.pumpAndSettle();
      expect(find.text('Vault locked'), findsNothing);
    });

    testWidgets('a clock set back by as long as the app was away does not keep it open', (tester) async {
      final vault = _FakeVault(pin: '1234');
      await pumpApp(tester, vault);
      await enterPin(tester, '1234');

      await leaveAndComeBack(tester, meanwhile: () => vault.on += const Duration(seconds: 20));
      await tester.pump();
      expect(find.text('Archive home'), findsOneWidget);
      await leaveAndComeBack(tester, meanwhile: () => vault.on += const Duration(hours: 2));
      await tester.pump();
      expect(find.text('Vault locked'), findsOneWidget);
      expect(find.text('Archive home'), findsNothing);
    });

    testWidgets('locks at once when asked to, and says so to the rest of the app', (tester) async {
      final vault = _FakeVault(pin: '1234');
      await pumpApp(tester, vault);
      expect(vault.locked.value, isTrue);
      await enterPin(tester, '1234');
      expect(vault.locked.value, isFalse);

      vault.lockNow();
      await tester.pump();
      expect(find.text('Archive home'), findsNothing);
      expect(find.text('Vault locked'), findsOneWidget);

      await enterPin(tester, '1234');
      expect(find.text('Archive home'), findsOneWidget);
      expect(vault.locked.value, isFalse);
    });

    testWidgets('switching the vault on does not lock you out of the screen you are on', (tester) async {
      final vault = _FakeVault();
      await pumpApp(tester, vault);

      vault.turnOn('1234');
      await tester.pump();
      expect(find.text('Archive home'), findsOneWidget);
      expect(find.text('Vault locked'), findsNothing);
      expect(vault.locked.value, isFalse);
    });
  });
}
