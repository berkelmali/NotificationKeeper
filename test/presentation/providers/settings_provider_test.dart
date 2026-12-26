import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/data/repositories/notification_repository.dart';
import 'package:app/data/services/alert_permission.dart';
import 'package:app/data/services/backup_service.dart';
import 'package:app/presentation/providers/settings_provider.dart';

/// Android's answers, scripted: [answers] is what each dialog returns.
class FakeAlertPermission implements AlertPermissionService {
  FakeAlertPermission(this.current, [List<AlertPermission>? answers]) : answers = answers ?? [];

  AlertPermission current;
  final List<AlertPermission> answers;
  int dialogs = 0;

  @override
  Future<AlertPermission> status() async => current;

  @override
  Future<AlertPermission> request() async {
    dialogs++;
    if (answers.isNotEmpty) current = answers.removeAt(0);
    return current;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Fresh, empty prefs before every test - avoids state leaking between
    // tests and matches a first-ever app launch.
    SharedPreferences.setMockInitialValues({});
  });

  group('Retention (Data Hygiene / BurnerWorker)', () {
    test('defaults to 0 (keep forever) on a fresh install', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.retentionDays, 0);
    });

    test('setRetentionDays updates state and persists across a reload', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();

      await settings.setRetentionDays(30);
      expect(settings.retentionDays, 30);

      // Simulate the app restarting: a brand-new provider reading the
      // same underlying SharedPreferences store.
      final reloaded = SettingsProvider();
      await reloaded.loadSettings();
      expect(reloaded.retentionDays, 30);
    });
  });

  group('Keyword Radar', () {
    test('starts empty', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.priorityKeywords, isEmpty);
    });

    test('addPriorityKeyword adds a trimmed keyword', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();

      await settings.addPriorityKeyword('  urgent  ');

      expect(settings.priorityKeywords, ['urgent']);
    });

    test('addPriorityKeyword ignores duplicates', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();

      await settings.addPriorityKeyword('urgent');
      await settings.addPriorityKeyword('urgent');

      expect(settings.priorityKeywords, ['urgent']);
    });

    test('addPriorityKeyword ignores an empty/whitespace-only entry', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();

      await settings.addPriorityKeyword('   ');

      expect(settings.priorityKeywords, isEmpty);
    });

    test('removePriorityKeyword removes exactly one entry', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();

      await settings.addPriorityKeyword('urgent');
      await settings.addPriorityKeyword('invoice');
      await settings.removePriorityKeyword('urgent');

      expect(settings.priorityKeywords, ['invoice']);
    });

    test('keyword list persists across a reload', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.addPriorityKeyword('billing');

      final reloaded = SettingsProvider();
      await reloaded.loadSettings();

      expect(reloaded.priorityKeywords, ['billing']);
    });
  });

  group('Biometric Lock', () {
    test('defaults to OFF so existing users are never locked out unexpectedly '
        'by an update alone', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.biometricLockEnabled, false);
    });

    test('setBiometricLockEnabled(true) persists across a reload', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.setBiometricLockEnabled(true);

      final reloaded = SettingsProvider();
      await reloaded.loadSettings();
      expect(reloaded.biometricLockEnabled, true);
    });
  });

  group('Instant Alerts', () {
    test('defaults to ON (opt-out, not opt-in) since it directly serves '
        'the "you just got a code" value of the app', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.instantAlertsEnabled, true);
    });

    test('can be turned off and that choice persists', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.setInstantAlertsEnabled(false);

      final reloaded = SettingsProvider();
      await reloaded.loadSettings();
      expect(reloaded.instantAlertsEnabled, false);
    });
  });

  group('Language selection', () {
    test('defaults to null (follow system language)', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.appLocale, isNull);
    });

    test('setAppLocale persists the chosen language code', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.setAppLocale(const Locale('tr'));

      final reloaded = SettingsProvider();
      await reloaded.loadSettings();
      expect(reloaded.appLocale?.languageCode, 'tr');
    });

    test('setAppLocale(null) clears back to "follow system"', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.setAppLocale(const Locale('en'));
      await settings.setAppLocale(null);

      final reloaded = SettingsProvider();
      await reloaded.loadSettings();
      expect(reloaded.appLocale, isNull);
    });
  });

  group('Code Shredder (new feature B)', () {
    test('defaults to 0 (keep codes) - destroying data is never the default '
        'for an existing user who never asked for it', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.otpShredMinutes, 0);
    });

    test('setOtpShredMinutes persists the chosen window across a restart', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();

      await settings.setOtpShredMinutes(15);
      expect(settings.otpShredMinutes, 15);

      final reloaded = SettingsProvider();
      await reloaded.loadSettings();
      expect(reloaded.otpShredMinutes, 15);
    });

    test('can be switched back off again', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.setOtpShredMinutes(60);
      await settings.setOtpShredMinutes(0);

      final reloaded = SettingsProvider();
      await reloaded.loadSettings();
      expect(reloaded.otpShredMinutes, 0);
    });

    test('notifies listeners so the settings card redraws immediately', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();

      var notified = 0;
      settings.addListener(() => notified++);
      await settings.setOtpShredMinutes(5);

      expect(notified, greaterThan(0));
    });
  });

  group('Photo vault', () {
    test('keeps photos by default, because the user asked for exactly that', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.capturePhotos, true);
    });

    test('turning it off persists across a restart', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.setCapturePhotos(false);

      final reloaded = SettingsProvider();
      await reloaded.loadSettings();
      expect(reloaded.capturePhotos, false);
    });
  });

  group('Alert permission (Android 13+)', () {
    test('asks once on first start: the alerts are on by default and need it', () async {
      final android = FakeAlertPermission(AlertPermission.denied, [AlertPermission.granted]);
      final settings = SettingsProvider(alertPermissionService: android);
      await settings.loadSettings();

      expect(await settings.askForAlertPermission(onlyIfNeverAsked: true), AlertPermission.granted);
      expect(android.dialogs, 1);
      expect(settings.alertsBlocked, false);
    });

    test('a "no" is remembered: the next start does not ask again, but says alerts are blocked', () async {
      final android = FakeAlertPermission(AlertPermission.denied, [AlertPermission.denied]);
      final settings = SettingsProvider(alertPermissionService: android);
      await settings.loadSettings();
      await settings.askForAlertPermission(onlyIfNeverAsked: true);

      final nextStart = SettingsProvider(alertPermissionService: android);
      await nextStart.loadSettings();
      await nextStart.askForAlertPermission(onlyIfNeverAsked: true);

      expect(android.dialogs, 1);
      expect(nextStart.alertsBlocked, true);
    });

    test('switching alerts on asks again, even after an earlier "no"', () async {
      final android = FakeAlertPermission(AlertPermission.denied, [AlertPermission.denied, AlertPermission.granted]);
      final settings = SettingsProvider(alertPermissionService: android);
      await settings.loadSettings();
      await settings.askForAlertPermission(onlyIfNeverAsked: true);

      await settings.setInstantAlertsEnabled(true);
      expect(await settings.askForAlertPermission(), AlertPermission.granted);
      expect(android.dialogs, 2);
    });

    test('nothing is asked, and nothing warns, while alerts are switched off', () async {
      final android = FakeAlertPermission(AlertPermission.blocked);
      final settings = SettingsProvider(alertPermissionService: android);
      await settings.loadSettings();
      await settings.setInstantAlertsEnabled(false);

      await settings.askForAlertPermission(onlyIfNeverAsked: true);

      expect(android.dialogs, 0);
      expect(settings.alertsBlocked, false);
    });

    test('a reminder or a digest asks also while alerts are switched off', () async {
      final android = FakeAlertPermission(AlertPermission.denied, [AlertPermission.granted]);
      final settings = SettingsProvider(alertPermissionService: android);
      await settings.loadSettings();
      await settings.setInstantAlertsEnabled(false);

      expect(await settings.askForAlertPermission(always: true), AlertPermission.granted);
      expect(android.dialogs, 1);
    });

    test('nothing is asked when Android already allows it', () async {
      final android = FakeAlertPermission(AlertPermission.granted);
      final settings = SettingsProvider(alertPermissionService: android);
      await settings.loadSettings();

      await settings.askForAlertPermission(onlyIfNeverAsked: true);

      expect(android.dialogs, 0);
    });

    test('allowing it in Android\'s settings clears the warning on return', () async {
      final android = FakeAlertPermission(AlertPermission.blocked);
      final settings = SettingsProvider(alertPermissionService: android);
      await settings.loadSettings();
      await settings.refreshAlertPermission();
      expect(settings.alertsBlocked, true);

      android.current = AlertPermission.granted;
      await settings.refreshAlertPermission();

      expect(settings.alertsBlocked, false);
    });
  });

  group('Taking on a restored backup', () {
    const channel = MethodChannel('com.example.notification_keeper/notifications');
    late Map<String, Object?> native;

    setUp(() {
      native = {};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        native[call.method] = call.arguments;
        return call.method == 'setOtpShredMinutes' ? 0 : true;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    });

    test('every choice the backup carried shows in Settings and reaches the native side', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();

      await settings.applyBackup(
        const BackupSettings(
          priorityKeywords: ['iade', 'son ödeme'],
          retentionDays: 30,
          quietHoursEnabled: true,
          quietHoursStart: 23 * 60,
          quietHoursEnd: 7 * 60 + 30,
          otpShredMinutes: 15,
          capturePhotos: false,
          instantAlertsEnabled: false,
        ),
        NotificationRepository(),
      );

      expect(settings.priorityKeywords, ['iade', 'son ödeme']);
      expect(settings.retentionDays, 30);
      expect(settings.quietHoursEnabled, true);
      expect(settings.quietHoursStart, const TimeOfDay(hour: 23, minute: 0));
      expect(settings.quietHoursEnd, const TimeOfDay(hour: 7, minute: 30));
      expect(settings.otpShredMinutes, 15);
      expect(settings.capturePhotos, false);
      expect(settings.instantAlertsEnabled, false);

      expect((native['updateKeywords'] as Map)['keywords'], ['iade', 'son ödeme']);
      expect((native['setRetentionDays'] as Map)['days'], 30);
      expect(native['setQuietHours'], {'enabled': true, 'startHour': 23, 'startMinute': 0, 'endHour': 7, 'endMinute': 30});
      expect((native['setOtpShredMinutes'] as Map)['minutes'], 15);
      expect((native['setCapturePhotos'] as Map)['enabled'], false);
      expect((native['setInstantAlertsEnabled'] as Map)['enabled'], false);

      // And they survive the next app start.
      final later = SettingsProvider();
      await later.loadSettings();
      expect(later.priorityKeywords, ['iade', 'son ödeme']);
      expect(later.quietHoursStart, const TimeOfDay(hour: 23, minute: 0));
    });

    test('a keyword added after a restore joins the restored ones instead of replacing them', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.applyBackup(const BackupSettings(priorityKeywords: ['iade']), NotificationRepository());

      await settings.addPriorityKeyword('kargo');

      expect(settings.priorityKeywords, ['iade', 'kargo']);
    });

    test('what an older backup does not carry is left as it was', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      await settings.setOtpShredMinutes(60);
      await settings.setQuietHoursEnabled(true);

      await settings.applyBackup(const BackupSettings(priorityKeywords: ['acil'], retentionDays: 7), NotificationRepository());

      expect(settings.otpShredMinutes, 60);
      expect(settings.quietHoursEnabled, true);
      expect(native.containsKey('setQuietHours'), false);
      expect(native.containsKey('setOtpShredMinutes'), false);
    });
  });
}
