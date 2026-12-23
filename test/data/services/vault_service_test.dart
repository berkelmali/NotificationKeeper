import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/data/services/vault_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  // How long the phone has been on, and which start of it that is.
  late Uptime uptime;
  void wait(Duration time) => uptime = (start: uptime.start, on: uptime.on + time);

  /// A service over the same storage, as after killing the app.
  VaultService open() => VaultService(prefs, uptime: () async => uptime);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    uptime = (start: 7, on: const Duration(hours: 5));
  });

  group('PIN format', () {
    test('accepts 4 to 8 digits only', () {
      expect(VaultService.isValidPin('1234'), isTrue);
      expect(VaultService.isValidPin('12345678'), isTrue);
      expect(VaultService.isValidPin('123'), isFalse);
      expect(VaultService.isValidPin('123456789'), isFalse);
      expect(VaultService.isValidPin('12a4'), isFalse);
      expect(VaultService.isValidPin(''), isFalse);
    });

    test('refuses to store an invalid PIN', () {
      expect(() => open().setPin('12'), throwsArgumentError);
    });
  });

  group('Registration and verification', () {
    test('the right PIN opens the vault, a wrong one does not', () async {
      final vault = open();
      await vault.setPin('482913');

      expect(vault.hasPin, isTrue);
      expect((await vault.verifyPin('482913')).isOk, isTrue);
      expect((await vault.verifyPin('000000')).result, PinCheckResult.wrong);
    });

    test('the PIN itself is never stored, only a salted hash', () async {
      await open().setPin('482913');
      for (final key in prefs.getKeys()) {
        expect(prefs.get(key).toString(), isNot(contains('482913')), reason: key);
      }
    });

    test('the same PIN set twice gets a different salt and hash', () async {
      final vault = open();
      await vault.setPin('1111');
      final firstHash = prefs.getString('vaultPinHash');
      await vault.setPin('1111');
      expect(prefs.getString('vaultPinHash'), isNot(firstHash));
      expect((await vault.verifyPin('1111')).isOk, isTrue);
    });

    test('clearPin turns the vault off', () async {
      final vault = open();
      await vault.setPin('1234');
      await vault.clearPin();
      expect(vault.hasPin, isFalse);
    });
  });

  group('Attempt limit', () {
    test('counts down the free attempts', () async {
      final vault = open();
      await vault.setPin('1234');

      final first = await vault.verifyPin('0000');
      expect(first.result, PinCheckResult.wrong);
      expect(first.attemptsLeft, VaultService.freeAttempts - 1);
    });

    test('locks out after the free attempts, even for the right PIN', () async {
      final vault = open();
      await vault.setPin('1234');
      PinCheck? last;
      for (var i = 0; i < VaultService.freeAttempts; i++) {
        last = await vault.verifyPin('0000');
      }
      expect(last!.result, PinCheckResult.lockedOut);
      expect(last.retryIn, VaultService.lockoutSteps.first);

      wait(const Duration(seconds: 10));
      final during = await vault.verifyPin('1234');
      expect(during.result, PinCheckResult.lockedOut);
    });

    test('the right PIN after the lockout opens and resets the counter', () async {
      final vault = open();
      await vault.setPin('1234');
      for (var i = 0; i < VaultService.freeAttempts; i++) {
        await vault.verifyPin('0000');
      }
      wait(VaultService.lockoutSteps.first);
      expect((await vault.verifyPin('1234')).isOk, isTrue);
      expect(vault.failedAttempts, 0);
      expect(await vault.lockoutRemaining(), isNull);
    });

    test('each further wrong attempt locks out for longer', () async {
      final vault = open();
      await vault.setPin('1234');
      for (var i = 0; i < VaultService.freeAttempts; i++) {
        await vault.verifyPin('0000');
      }
      wait(VaultService.lockoutSteps[0]);
      final second = await vault.verifyPin('0000');
      expect(second.retryIn, VaultService.lockoutSteps[1]);
    });

    test('a restart does not reset the lockout', () async {
      await open().setPin('1234');
      for (var i = 0; i < VaultService.freeAttempts; i++) {
        await open().verifyPin('0000');
      }
      final reopened = open();
      wait(const Duration(seconds: 5));
      expect(await reopened.lockoutRemaining(), const Duration(seconds: 25));
      expect((await reopened.verifyPin('1234')).result, PinCheckResult.lockedOut);
    });

    test('a restart of the phone does not shorten it, only a finished one is over for good', () async {
      final vault = open();
      await vault.setPin('1234');
      for (var i = 0; i < VaultService.freeAttempts; i++) {
        await vault.verifyPin('0000');
      }
      wait(const Duration(seconds: 20));
      // On again: the phone counts from zero, and this may already be more
      // than it was when the lockout began.
      for (final (start, on) in [(8, const Duration(seconds: 9)), (9, const Duration(hours: 9))]) {
        uptime = (start: start, on: on);
        expect(await vault.lockoutRemaining(), VaultService.lockoutSteps.first);
        wait(const Duration(seconds: 10));
        expect(await vault.lockoutRemaining(), const Duration(seconds: 20));
      }

      wait(const Duration(seconds: 20));
      expect(await vault.lockoutRemaining(), isNull);
      uptime = (start: 10, on: Duration.zero);
      expect(await vault.lockoutRemaining(), isNull);
      expect(vault.failedAttempts, VaultService.freeAttempts, reason: 'the next wrong one still costs a longer wait');
      expect((await vault.verifyPin('0000')).retryIn, VaultService.lockoutSteps[1]);
    });
  });

  group('wrong PINs', () {
    test('are kept with their time, the last ones', () async {
      final vault = open();
      await vault.setPin('1234');
      for (var i = 0; i < 3; i++) {
        await vault.verifyPin('0000');
      }
      expect(open().failures, hasLength(3));
      expect(DateTime.now().difference(open().failures.first), lessThan(const Duration(minutes: 1)));

      // More tries than are kept.
      await prefs.setStringList('vaultFailures', [for (var i = 1; i <= VaultService.maxFailures; i++) '$i']);
      await open().verifyPin('0000');
      expect(open().failures, hasLength(VaultService.maxFailures));
      expect(open().failures.last.millisecondsSinceEpoch, 2);
    });

    test('are told of once, and not the ones the owner has just made', () async {
      final vault = open();
      await vault.setPin('1234');
      await vault.verifyPin('0000');
      final now = DateTime.now();
      expect(await vault.takeNewFailures(now: now), isEmpty);
      await prefs.remove('vaultFailuresSeen');
      expect(await vault.takeNewFailures(now: now.add(const Duration(hours: 1))), hasLength(1));
      expect(await vault.takeNewFailures(now: now.add(const Duration(hours: 2))), isEmpty);
      expect(vault.failures, hasLength(1));
    });

    test('go with the PIN', () async {
      final vault = open();
      await vault.setPin('1234');
      await vault.verifyPin('0000');
      await vault.clearPin();
      expect(vault.failures, isEmpty);
    });
  });
}
