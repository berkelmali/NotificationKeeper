import 'package:app/data/repositories/notification_repository.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/data/services/backup_service.dart';
import 'package:app/data/services/vault_service.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/l10n/generated/app_localizations_en.dart';
import 'package:app/presentation/providers/app_list_provider.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/listener_status_provider.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/providers/settings_provider.dart';
import 'package:app/presentation/providers/stats_provider.dart';
import 'package:app/presentation/providers/vault_provider.dart';
import 'package:app/presentation/screens/app_detail_screen.dart';
import 'package:app/presentation/screens/auto_backup_screen.dart';
import 'package:app/presentation/screens/settings_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/util/message_label.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVault extends VaultProvider {
  _FakeVault(this.pin);

  final String? pin;

  @override
  bool get hasPin => pin != null;

  @override
  Future<PinCheck> verifyPin(String entered) async =>
      entered == pin ? const PinCheck(PinCheckResult.ok) : const PinCheck(PinCheckResult.wrong, attemptsLeft: 4);
}

/// What the user decides about keeping: of one app alone, in a backup, and
/// whether the screen may be captured.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  const tools = MethodChannel('com.example.notification_keeper/tools');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final l10n = AppLocalizationsEn();

  late List<MethodCall> calls;
  late Map<String, Map<String, Object>> choices;
  late Map<String, Object?> answers;
  late int photos;
  late bool refuses;

  List<Object?> argumentsOf(String method) => [for (final call in calls) if (call.method == method) call.arguments];

  setUp(() {
    SharedPreferences.setMockInitialValues({'retentionDays': 30});
    calls = [];
    choices = {};
    photos = 0;
    refuses = false;
    answers = {};
    messenger.setMockMethodCallHandler(channel, (call) async {
      return switch (call.method) {
        'getAllNotifications' || 'getMonitoredApps' || 'getInstalledApps' => <Object?>[],
        'getPhotoStorageStats' => {'count': photos, 'bytes': photos * 1024 * 1024},
        _ => null,
      };
    });
    messenger.setMockMethodCallHandler(tools, (call) async {
      calls.add(call);
      if (call.method == 'appChoices') return choices;
      if (refuses && call.method.startsWith('set')) throw PlatformException(code: 'x');
      return answers[call.method];
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(tools, null);
  });

  Future<SettingsProvider> pump(WidgetTester tester, Widget screen, {String? pin}) async {
    tester.view.physicalSize = const Size(1080, 12000);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final settings = SettingsProvider();
    await tester.runAsync(settings.loadSettings);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider<VaultProvider>(create: (_) => _FakeVault(pin)),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => StatsProvider()),
        ChangeNotifierProvider(create: (_) => AppListProvider()),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
        ChangeNotifierProvider(create: (_) => ListenerStatusProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
    return settings;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  bool isOn(WidgetTester tester, String title) =>
      tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title)).value;

  group('one app alone', () {
    const page = AppDetailScreen(packageName: 'com.bank', appName: 'Bank');

    testWidgets('follows all apps until something is chosen for it', (tester) async {
      choices = {'com.other': {'titleOnly': true}};
      await pump(tester, page);
      expect(isOn(tester, l10n.titleOnlyTitle), isFalse);
      expect(find.text('As for all apps (30 days)'), findsOneWidget);

      await tap(tester, l10n.titleOnlyTitle);
      expect(argumentsOf('setTitleOnly'), [{'packageName': 'com.bank', 'on': true}]);
      expect(isOn(tester, l10n.titleOnlyTitle), isTrue);

      await tap(tester, l10n.appRetentionTitle);
      await tap(tester, '7 days');
      await tap(tester, l10n.appRetentionTitle);
      await tap(tester, l10n.keepForever);
      expect(find.text(l10n.keepForever), findsOneWidget);
      await tap(tester, l10n.appRetentionTitle);
      await tap(tester, 'As for all apps (30 days)');
      expect(argumentsOf('setAppRetention'), [
        {'packageName': 'com.bank', 'days': 7},
        {'packageName': 'com.bank', 'days': 0},
        {'packageName': 'com.bank', 'days': null},
      ]);
      expect(isOn(tester, l10n.titleOnlyTitle), isTrue, reason: 'one choice leaves the other alone');
    });

    testWidgets('shows what was chosen, and leaving the choice changes nothing', (tester) async {
      choices = {'com.bank': {'titleOnly': true, 'retentionDays': 1}};
      await pump(tester, page);
      expect(isOn(tester, l10n.titleOnlyTitle), isTrue);
      await tap(tester, '1 day');
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(argumentsOf('setAppRetention'), isEmpty);
    });

    testWidgets('does not claim what could not be saved', (tester) async {
      refuses = true;
      await pump(tester, page);
      await tap(tester, l10n.titleOnlyTitle);
      expect(isOn(tester, l10n.titleOnlyTitle), isFalse);
    });

    test('a message without its text says so, one with a photo does not', () {
      NotificationModel message(Map<String, Object?> more) =>
          NotificationModel.fromMap({'id': 1, 'packageName': 'com.bank', 'title': 'Bank', 'timestamp': 1, ...more});
      expect(messageBody(message({}), l10n), 'No text');
      expect(messagePreview(message({}), l10n), 'No text');
      expect(messageBody(message({'imagePath': '/a.jpg'}), l10n), '');
      expect(messageBody(message({'content': 'Hi'}), l10n), 'Hi');
    });
  });

  group('a backup with photos and files', () {
    testWidgets('is offered with its size, and Android writes it', (tester) async {
      photos = 3;
      await pump(tester, const SettingsScreen());
      await tap(tester, l10n.backupNowTitle);
      expect(isOn(tester, l10n.backupFilesTitle), isTrue);
      expect(find.text('3 files, 3.0 MB'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'parola');
      await tap(tester, l10n.createBackupAction);
      expect(argumentsOf('writeBackup'), [{'password': 'parola'}]);
      // It answered with nothing: no room.
      expect(find.text(l10n.backupNoRoom), findsOneWidget);
      expect(find.text(l10n.backupWorking), findsNothing);
    });

    testWidgets('says when it cannot be written, and gives the screen back', (tester) async {
      photos = 1;
      await pump(tester, const SettingsScreen());
      messenger.setMockMethodCallHandler(tools, (call) async => throw PlatformException(code: 'x', message: 'disk'));
      await tap(tester, l10n.backupNowTitle);
      expect(find.text('1 file, 1.0 MB'), findsOneWidget);
      await tap(tester, l10n.createBackupAction);
      expect(find.textContaining('disk'), findsOneWidget);
      expect(find.text(l10n.backupWorking), findsNothing);
    });

    testWidgets('is no question when nothing is kept', (tester) async {
      await pump(tester, const SettingsScreen());
      await tap(tester, l10n.backupNowTitle);
      expect(find.text(l10n.backupFilesTitle), findsNothing);
    });

    testWidgets('can be the automatic one', (tester) async {
      answers['autoBackup'] = {'on': true, 'days': 7, 'files': false};
      await pump(tester, const AutoBackupScreen());
      expect(isOn(tester, l10n.backupFilesTitle), isFalse);
      await tap(tester, l10n.backupFilesTitle);
      expect(argumentsOf('setAutoBackupFiles'), [{'on': true}]);
      expect(isOn(tester, l10n.backupFilesTitle), isTrue);
    });
  });

  group('screenshots', () {
    testWidgets('are forbidden by a switch, and allowed again only with the PIN', (tester) async {
      await pump(tester, const SettingsScreen(), pin: '1234');
      expect(isOn(tester, l10n.blockScreenshotsTitle), isFalse);
      await tap(tester, l10n.blockScreenshotsTitle);
      expect(argumentsOf('setBlockScreenshots'), [{'on': true}]);

      await tap(tester, l10n.blockScreenshotsTitle);
      expect(isOn(tester, l10n.blockScreenshotsTitle), isTrue);
      expect(argumentsOf('setBlockScreenshots'), hasLength(1));
      for (final digit in ['1', '2', '3', '4']) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tap(tester, l10n.vaultContinue);
      expect(argumentsOf('setBlockScreenshots').last, {'on': false});
      expect(isOn(tester, l10n.blockScreenshotsTitle), isFalse);
    });

    testWidgets('the switch shows how it is, and needs no PIN where there is none', (tester) async {
      answers['blockScreenshots'] = true;
      await pump(tester, const SettingsScreen());
      expect(isOn(tester, l10n.blockScreenshotsTitle), isTrue);
      await tap(tester, l10n.blockScreenshotsTitle);
      expect(isOn(tester, l10n.blockScreenshotsTitle), isFalse);
    });

    test('a backup can forbid them, but not allow them', () async {
      final settings = SettingsProvider();
      await settings.setBlockScreenshots(true);
      expect(settings.backupSettings.toJson()['blockScreenshots'], isTrue);
      await settings.applyBackup(const BackupSettings(blockScreenshots: false), NotificationRepository());
      expect(settings.blockScreenshots, isTrue);

      final other = SettingsProvider();
      await other.applyBackup(const BackupSettings(blockScreenshots: true), NotificationRepository());
      expect(other.blockScreenshots, isTrue);
      expect(argumentsOf('setBlockScreenshots'), [{'on': true}, {'on': true}]);
    });
  });
}
