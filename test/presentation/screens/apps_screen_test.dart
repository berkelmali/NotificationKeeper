import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_list_provider.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/providers/settings_provider.dart';
import 'package:app/presentation/providers/stats_provider.dart';
import 'package:app/presentation/screens/apps_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/util/chat_time.dart';
import 'package:app/presentation/widgets/activity_card.dart';
import 'package:app/presentation/widgets/noise_pop_card.dart';

/// The Apps tab: numbers that keep up with the archive, and a list that can be
/// searched and switched without what one is after going out of sight.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');

  late int kept;
  late DateTime? pausedUntil;

  Map<String, Object?> notification(int id) => {
        'id': id,
        'packageName': 'com.whatsapp',
        'title': 'Ayşe',
        'content': 'Mesaj $id',
        'timestamp': 1700000000000 + id,
        'category': 'msg',
        'isGroupSummary': false,
      };

  Map<String, Object?> app(String packageName, String name, {bool monitored = false, int count = 0}) =>
      {'packageName': packageName, 'appName': name, 'isMonitored': monitored, 'notificationCount': count};

  setUp(() {
    kept = 2;
    pausedUntil = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          return [for (var id = 1; id <= kept; id++) notification(id)];
        case 'getStats':
          return {
            'totalCount': kept,
            'todayCount': kept,
            'weekCount': kept,
            'appCounts': {'com.whatsapp': kept},
          };
        case 'getMonitoredApps':
          return [
            {
              ...app('com.whatsapp', 'WhatsApp', monitored: true, count: 2),
              'snoozedUntil': pausedUntil?.millisecondsSinceEpoch,
            },
            app('com.saat', 'Saat'),
            app('com.sarj', 'Şarj'),
          ];
        case 'setAppsMonitored':
          return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  late NotificationProvider notifications;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    notifications = NotificationProvider();
    final stats = StatsProvider();
    await notifications.fetchNotifications();
    await stats.fetchStats();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: notifications),
        ChangeNotifierProvider.value(value: stats),
        ChangeNotifierProvider(create: (_) => AppListProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AppsScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  final l10n = lookupAppLocalizations(const Locale('tr'));
  double top(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

  testWidgets('counts what the archive holds, as it changes', (tester) async {
    await pump(tester);
    expect(find.text(l10n.appsNotificationCount(2)), findsOneWidget);

    // Three more arrive while the app is open; the app list is not read again.
    kept = 5;
    await notifications.fetchNotifications(silent: true);
    await tester.pumpAndSettle();
    expect(find.text(l10n.appsNotificationCount(5)), findsOneWidget);

    notifications.deleteWithUndo(1);
    await tester.pumpAndSettle();
    expect(find.text(l10n.appsNotificationCount(4)), findsOneWidget);
    notifications.undoDelete(1);
  });

  testWidgets('says of an app that is paused that nothing is being saved, and until when', (tester) async {
    pausedUntil = DateTime.now().add(const Duration(days: 1));
    await pump(tester);
    expect(find.text(l10n.pausedUntil(pauseEnd(pausedUntil!, 'tr'))), findsOneWidget);
    expect(find.text(l10n.appsNotificationCount(2)), findsNothing);

    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.pausedUntil(pauseEnd(pausedUntil!, 'tr'))));
    await tester.pumpAndSettle();
    expect(find.text(l10n.cancelSnooze), findsOneWidget);
  });

  testWidgets('offers to pause only what is being saved', (tester) async {
    await pump(tester);
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.byTooltip(l10n.snoozeTooltip), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.byTooltip(l10n.openAppAction('WhatsApp')), findsOneWidget);
    expect(find.byTooltip(l10n.snoozeTooltip), findsNothing);
  });

  testWidgets('makes room for what a search finds, and stays in the field', (tester) async {
    await pump(tester);
    expect(find.byType(ActivityCard), findsOneWidget);
    final before = top(tester, 'Saat');

    await tester.showKeyboard(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 's');
    await tester.pumpAndSettle();
    expect(find.byType(ActivityCard), findsNothing);
    expect(find.byType(NoisePopCard), findsNothing);
    // In the upper half of the screen, clear of the keyboard.
    expect(top(tester, 'Saat'), lessThan(before));
    expect(top(tester, 'Saat'), lessThan(2400 / 2.75 / 2));
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.widget.focusNode.hasFocus, isTrue);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.byType(ActivityCard), findsOneWidget);
    expect(field.widget.focusNode.hasFocus, isTrue);
  });

  testWidgets('an app switched off stays under the finger', (tester) async {
    await pump(tester);
    final before = top(tester, 'WhatsApp');
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    expect(top(tester, 'WhatsApp'), before);
    expect(find.text(l10n.appsMonitoredCount(0, 3)), findsOneWidget);
  });
}
