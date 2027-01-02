import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/domain/cards/spending.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_list_provider.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/providers/stats_provider.dart';
import 'package:app/presentation/screens/auto_backup_screen.dart';
import 'package:app/presentation/screens/hidden_apps_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/link_chips.dart';
import 'package:app/presentation/widgets/spending_card.dart';

/// Apps behind the PIN, the automatic backup, and what is read out of notifications.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  const tools = MethodChannel('com.example.notification_keeper/tools');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late Map<String, Object?> backup;
  Object? picked;
  var opens = true;

  Map<String, Object?> row(int id, String app, String text) => {
        'id': id,
        'packageName': app,
        'title': 'Ayşe',
        'content': text,
        'timestamp': 1700000000000 + id,
        'category': 'msg',
        'messagingUser': 'Ayşe',
        'isGroupSummary': false,
        'isRead': false,
        'isStarred': false,
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    backup = {'on': false, 'days': 7};
    picked = true;
    opens = true;
    messenger.setMockMethodCallHandler(channel, (call) async => switch (call.method) {
          'getAllNotifications' => [row(1, 'com.whatsapp', 'Selam'), row(2, 'com.secret', 'Gizli')],
          'getMonitoredApps' => <Object?>[],
          _ => null,
        });
    messenger.setMockMethodCallHandler(tools, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'hiddenApps':
          return ['com.secret'];
        case 'autoBackup':
          return backup;
        case 'startAutoBackup':
          if (picked == true) backup = {'on': true, 'days': call.arguments['days'], 'folder': 'Yedek', 'last': 1700000000000, 'size': 2048};
          return picked;
        case 'openLink':
          return opens;
      }
      return true;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(tools, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<NotificationProvider> archive() async {
    final provider = NotificationProvider();
    addTearDown(provider.dispose);
    await provider.loadHiddenApps();
    await provider.fetchNotifications();
    return provider;
  }

  Future<void> pump(WidgetTester tester, Widget screen, {NotificationProvider? provider}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        provider == null
            ? ChangeNotifierProvider(create: (_) => NotificationProvider())
            : ChangeNotifierProvider.value(value: provider),
        ChangeNotifierProvider(create: (_) => AppListProvider()),
        ChangeNotifierProvider(create: (_) => StatsProvider()),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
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
  }

  group('hidden apps', () {
    test('are nowhere until they are asked for, and gone again at once', () async {
      final provider = await archive();
      expect(provider.allNotifications.map((n) => n.id), [1]);
      expect(provider.conversations, hasLength(1));
      expect(provider.countByApp.keys, ['com.whatsapp']);

      await provider.showHidden(true);
      expect(provider.conversations, hasLength(2));
      provider.filterByApp('com.secret');
      // Without waiting for anything: the app is being left.
      unawaited(provider.showHidden(false));
      expect(provider.allNotifications.map((n) => n.id), [1]);
      expect(provider.selectedApp, isNull);
      expect(provider.notifications, hasLength(1));
    });

    test('a deleted one that comes back stays out of sight', () async {
      final provider = await archive();
      await provider.showHidden(true);
      provider.deleteWithUndo(2);
      unawaited(provider.showHidden(false));
      expect(provider.undoDelete(2), isTrue);
      expect(provider.allNotifications.map((n) => n.id), [1]);
    });

    testWidgets('are picked from the apps there are', (tester) async {
      final provider = (await tester.runAsync(archive))!;
      await pump(tester, const HiddenAppsScreen(), provider: provider);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'WhatsApp'));
      await tester.pumpAndSettle();
      expect(calls.lastWhere((c) => c.method == 'setHiddenApps').arguments['packages'], unorderedEquals(['com.secret', 'com.whatsapp']));
      expect(provider.allNotifications, isEmpty);

      await tester.tap(find.widgetWithText(SwitchListTile, 'Show them for now'));
      await tester.pumpAndSettle();
      expect(provider.allNotifications, hasLength(2));
    });
  });

  group('the automatic backup', () {
    Future<void> fill(WidgetTester tester, String password, String again) async {
      await tester.enterText(find.byType(TextField).first, password);
      await tester.enterText(find.byType(TextField).last, again);
      await tester.tap(find.text('Choose a folder and start'));
      await tester.pumpAndSettle();
    }

    testWidgets('wants a password that is long enough, twice', (tester) async {
      await pump(tester, const AutoBackupScreen());
      await fill(tester, 'kisa', 'kisa');
      expect(find.text('At least 8 characters'), findsOneWidget);
      await fill(tester, 'yeterince uzun', 'yeterince uzum');
      expect(find.text('The two are not the same'), findsOneWidget);
      expect(calls.where((c) => c.method == 'startAutoBackup'), isEmpty);

      await tester.tap(find.text('Daily'));
      // The space at the end is one the restore would not know of.
      await fill(tester, 'yeterince uzun ', 'yeterince uzun');
      expect(calls.singleWhere((c) => c.method == 'startAutoBackup').arguments, {'password': 'yeterince uzun', 'days': 1});
      expect(find.text('Backup written'), findsOneWidget);
      expect(find.textContaining('Folder: Yedek'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('no folder picked is no error; one that cannot be written to is', (tester) async {
      await pump(tester, const AutoBackupScreen());
      picked = null;
      await fill(tester, 'yeterince uzun', 'yeterince uzun');
      expect(find.byType(SnackBar), findsNothing);
      picked = false;
      await fill(tester, 'yeterince uzun', 'yeterince uzun');
      expect(find.textContaining('could not be written to'), findsOneWidget);
    });

    testWidgets('says when the last one failed', (tester) async {
      backup = {'on': true, 'days': 7, 'failed': true, 'last': 1700000000000, 'size': 10};
      await pump(tester, const AutoBackupScreen());
      expect(find.text('The last backup could not be written'), findsOneWidget);
      await tester.tap(find.text('Stop the automatic backup'));
      await tester.pumpAndSettle();
      expect(calls.map((c) => c.method), contains('stopAutoBackup'));
    });
  });

  testWidgets('a link opens, and is copied when nothing here opens it', (tester) async {
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    await pump(tester, const Scaffold(body: LinkChips(text: 'Ara: 0212 555 10 20 ya da www.example.com')));
    await tester.tap(find.widgetWithText(ActionChip, '0212 555 10 20'));
    await tester.pumpAndSettle();
    expect(calls.last.arguments['uri'], 'tel:02125551020');
    expect(copied, isNull);
    opens = false;
    await tester.tap(find.widgetWithText(ActionChip, 'www.example.com'));
    await tester.pumpAndSettle();
    expect(calls.last.arguments['uri'], 'https://www.example.com');
    expect(copied, 'www.example.com');
  });

  testWidgets('spending is this month\'s, next to last month\'s', (tester) async {
    Payment paid(double amount, DateTime at, {String currency = 'TRY', String? place}) => Payment(
          amount: amount,
          currency: currency,
          place: place,
          notification: NotificationModel(id: at.day, packageName: 'bank', timestamp: at.millisecondsSinceEpoch, isGroupSummary: false),
        );
    await pump(
      tester,
      Scaffold(
        body: SpendingCard(now: DateTime(2027, 1, 5), payments: [
          paid(100, DateTime(2027, 1, 4), place: 'MIGROS'),
          paid(50.5, DateTime(2027, 1, 2)),
          paid(12, DateTime(2027, 1, 1), currency: 'USD'),
          paid(900, DateTime(2026, 12, 31)),
          paid(7, DateTime(2026, 11, 30)),
        ]),
      ),
    );
    expect(find.textContaining('150.50'), findsOneWidget);
    expect(find.textContaining('12.00'), findsOneWidget);
    expect(find.text('3 payments this month'), findsOneWidget);
    expect(find.textContaining('900.00'), findsOneWidget);
    await tester.tap(find.byType(SpendingCard));
    await tester.pumpAndSettle();
    expect(find.text('MIGROS'), findsOneWidget);
  });
}
