import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/providers/settings_provider.dart';
import 'package:app/presentation/screens/archive_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/notification_card.dart';
import 'package:app/presentation/widgets/notification_detail_sheet.dart';
import 'package:app/presentation/widgets/selection_bar.dart';

/// The Notifications tab: picking several, swiping, and what stands by the search.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<(String, Object?)> calls;
  String? copied;

  setUp(() {
    SharedPreferences.setMockInitialValues({'searchHistory': <String>['fatura']});
    calls = [];
    copied = null;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'getAllNotifications') {
        calls.add((call.method, call.arguments));
        return true;
      }
      return [
        for (final (id, text) in const [(1, 'Fatura geldi'), (2, 'Toplantı var'), (3, 'Paket yolda')])
          {
            'id': id,
            'packageName': 'com.example.app$id',
            'title': 'Başlık $id',
            'content': text,
            'timestamp': DateTime.now().millisecondsSinceEpoch - 60000 * id,
            'isGroupSummary': false,
            'isRead': id == 1,
            'isStarred': false,
            if (id == 3) 'sourceDevice': 'Evdeki Cihaz',
          },
      ];
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<NotificationProvider> pumpArchive(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final settings = SettingsProvider();
    await settings.loadSettings();
    final archive = NotificationProvider();
    await archive.fetchNotifications();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: archive),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
        ChangeNotifierProvider.value(value: settings),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ArchiveScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    return archive;
  }

  Finder card(String text) => find.widgetWithText(NotificationCard, text);

  testWidgets('a long press picks, and then a tap picks as well', (tester) async {
    await pumpArchive(tester);
    await tester.longPress(card('Fatura geldi'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(card('Paket yolda'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.byType(NotificationDetailSheet), findsNothing);

    await tester.tap(find.byTooltip('Copy text'));
    await tester.pumpAndSettle();
    expect(copied, 'Başlık 3\nPaket yolda\n\nBaşlık 1\nFatura geldi', reason: 'the oldest first');
    expect(find.byType(SelectionBar), findsNothing);
  });

  testWidgets('Back ends picking before it leaves the screen', (tester) async {
    await pumpArchive(tester);
    await tester.longPress(card('Fatura geldi'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SelectionBar), findsNothing);
    expect(find.byType(ArchiveScreen), findsOneWidget);
  });

  testWidgets('several are deleted with one undo', (tester) async {
    final archive = await pumpArchive(tester);
    await tester.longPress(card('Fatura geldi'));
    await tester.pumpAndSettle();
    await tester.tap(card('Toplantı var'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(archive.notifications.map((n) => n.id), [3]);
    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();
    expect(archive.notifications, hasLength(3));
    expect(calls.where((c) => c.$1 == 'deleteNotification'), isEmpty);
  });

  testWidgets('a swipe to the right stars, and the row stays', (tester) async {
    final archive = await pumpArchive(tester);
    await tester.drag(card('Toplantı var'), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(archive.notifications.singleWhere((n) => n.isStarred).id, 2);
    expect(card('Toplantı var'), findsOneWidget);
  });

  testWidgets('a filter is tapped into the search', (tester) async {
    final archive = await pumpArchive(tester);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'is:unread'));
    await tester.pumpAndSettle();
    expect(archive.notifications.map((n) => n.id), [2, 3]);
    await tester.enterText(find.byType(TextField), 'is:unread paket');
    await tester.pumpAndSettle();
    expect(archive.notifications.map((n) => n.id), [3]);
  });

  testWidgets('a recent search is searched for again', (tester) async {
    final archive = await pumpArchive(tester);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'fatura'));
    await tester.pumpAndSettle();
    expect(archive.notifications.map((n) => n.id), [1]);
  });

  testWidgets('what came from the other phone says so, and can be looked at alone', (tester) async {
    final archive = await pumpArchive(tester);
    final l10n = lookupAppLocalizations(const Locale('en'));
    Finder badge(String text) => find.descendant(of: find.widgetWithText(NotificationCard, text), matching: find.byIcon(Icons.phonelink_rounded));
    expect(badge('Paket yolda'), findsOneWidget);
    expect(badge('Toplantı var'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(l10n.fromDevice('Evdeki Cihaz'))), findsOneWidget);

    await tester.drag(find.text(l10n.filterAll), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.filterRemote));
    await tester.pumpAndSettle();
    expect(archive.filterMode, 'remote');
    expect(find.byType(NotificationCard), findsOneWidget);
    expect(find.text('Paket yolda'), findsOneWidget);
  });
}
