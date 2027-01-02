import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/data/services/vault_service.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_list_provider.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/listener_status_provider.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/providers/settings_provider.dart';
import 'package:app/presentation/providers/stats_provider.dart';
import 'package:app/presentation/providers/vault_provider.dart';
import 'package:app/presentation/screens/settings_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';

/// The vault with this PIN, or without one.
class _FakeVault extends VaultProvider {
  _FakeVault(this.pin);

  String? pin;

  @override
  bool get hasPin => pin != null;

  @override
  bool get biometricEnabled => false;

  @override
  Future<PinCheck> verifyPin(String candidate) async =>
      candidate == pin ? const PinCheck(PinCheckResult.ok) : const PinCheck(PinCheckResult.wrong, attemptsLeft: 4);

  @override
  Future<void> disable() async {
    pin = null;
    notifyListeners();
  }
}

/// Answers with the file at [path].
class _FakePicker extends FilePicker {
  _FakePicker(this.path);

  final String path;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async =>
      FilePickerResult([PlatformFile(name: 'yedek.nkbackup', size: 1, path: path)]);
}

/// Who may make a backup with the hidden apps in it, and what restoring one says.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  const tools = MethodChannel('com.example.notification_keeper/tools');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<String> hidden;
  late List<String> inserted;
  late NotificationProvider archive;

  Map<String, Object?> row(int id, String app) => {
        'id': id,
        'packageName': app,
        'title': 'Ayşe',
        'content': 'Selam',
        'timestamp': 1700000000000 + id,
        'isGroupSummary': false,
        'isRead': false,
        'isStarred': false,
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    hidden = [];
    inserted = ['com.whatsapp'];
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          return [for (final (i, app) in inserted.indexed) row(i + 1, app)];
        case 'getMonitoredApps' || 'getInstalledApps':
          return <Object?>[];
        case 'restoreNotifications':
          final apps = [for (final n in call.arguments['notifications'] as List) (n as Map)['packageName'] as String];
          inserted.addAll(apps);
          // Android tells of them before the restore has answered.
          await archive.fetchNotifications(silent: true);
          expect(archive.allNotifications.map((n) => n.packageName), isNot(contains('com.secret')));
          return {'restored': apps.length, 'skipped': 0};
      }
      return null;
    });
    messenger.setMockMethodCallHandler(tools, (call) async {
      if (call.method == 'hiddenApps') return hidden;
      if (call.method == 'setHiddenApps') {
        hidden = [...(call.arguments['packages'] as List).cast<String>()];
        return true;
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(tools, null);
  });

  Future<void> openSettings(WidgetTester tester, {String? pin}) async {
    // Tall enough for the whole page: what is asked here is what a tap does.
    tester.view.physicalSize = const Size(1080, 14000);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    archive = NotificationProvider();
    addTearDown(archive.dispose);
    await tester.runAsync(() async {
      await archive.loadHiddenApps();
      await archive.fetchNotifications();
    });
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: archive),
        ChangeNotifierProvider<VaultProvider>(create: (_) => _FakeVault(pin)),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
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
        home: const SettingsScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> enterPin(WidgetTester tester, String pin) async {
    for (final digit in pin.split('')) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tap(tester, 'Continue');
  }

  group('a backup with hidden apps in it', () {
    for (final (row, opens) in [('Back up now', 'Create backup'), ('Automatic backup', 'Choose a folder and start')]) {
      testWidgets('is made after the PIN: $row', (tester) async {
        hidden = ['com.secret'];
        await openSettings(tester, pin: '1234');
        await tap(tester, row);
        expect(find.text(opens), findsNothing);
        await enterPin(tester, '9999');
        expect(find.text(opens), findsNothing);
        await enterPin(tester, '1234');
        expect(find.text(opens), findsOneWidget);
      });

      testWidgets('needs no PIN without them, or while they are shown: $row', (tester) async {
        await openSettings(tester, pin: '1234');
        await tap(tester, row);
        expect(find.text(opens), findsOneWidget);
        Navigator.of(tester.element(find.text(opens))).pop();
        await tester.pumpAndSettle();

        await tester.runAsync(() => archive.setHiddenApps({'com.secret'}));
        await tester.runAsync(() => archive.showHidden(true));
        await tester.pumpAndSettle();
        await tap(tester, row);
        expect(find.text(opens), findsOneWidget);
      });
    }
  });

  group('restoring one', () {
    Future<void> restore(WidgetTester tester) async {
      final folder = Directory.systemTemp.createTempSync('hidden_apps_backup_');
      addTearDown(() => folder.deleteSync(recursive: true));
      final file = File('${folder.path}/yedek.nkbackup')
        ..writeAsStringSync('NKPLAIN1:${jsonEncode({
              'notifications': [row(1, 'com.secret')],
              'hiddenApps': ['com.secret'],
            })}');
      FilePicker.platform = _FakePicker(file.path);
      await tap(tester, 'Restore from backup');
      await tester.tap(find.text('Restore'));
      for (var i = 0; i < 50 && find.byType(SnackBar).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('without a PIN they stay hidden, and it says how to see them', (tester) async {
      await openSettings(tester);
      expect(find.text('Anyone holding your unlocked phone can open the archive'), findsOneWidget);
      await restore(tester);
      expect(hidden, ['com.secret']);
      expect(archive.allNotifications.map((n) => n.packageName), ['com.whatsapp']);
      // In the message, and on the vault's row for whoever missed it.
      expect(find.textContaining('1 app is hidden. Set up the vault to see it'), findsNWidgets(2));
      await tap(tester, 'Set up');
      expect(find.text('Create your vault PIN'), findsOneWidget);
    });

    testWidgets('with a PIN it only says that they are hidden', (tester) async {
      await openSettings(tester, pin: '1234');
      await restore(tester);
      expect(find.textContaining('1 app is hidden'), findsOneWidget);
      expect(find.textContaining('Set up the vault'), findsNothing);
    });
  });

  group('turning the vault off', () {
    testWidgets('shows them again to whoever knows the PIN', (tester) async {
      hidden = ['com.secret'];
      await openSettings(tester, pin: '1234');
      await tap(tester, 'Vault lock');
      await enterPin(tester, '1234');
      expect(hidden, isEmpty);
    });

    testWidgets('that has no PIN shows nothing more', (tester) async {
      hidden = ['com.secret'];
      SharedPreferences.setMockInitialValues({'biometricLockEnabled': true});
      await openSettings(tester);
      await tester.runAsync(
        () => tester.element(find.byType(SettingsScreen)).read<SettingsProvider>().setBiometricLockEnabled(true),
      );
      await tester.pumpAndSettle();
      await tap(tester, 'Vault lock');
      expect(hidden, ['com.secret']);
    });
  });
}
