import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/widgets/mark_read_button.dart';

/// "Mark all as read": only what is on show, and with a way back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  late List<(List<Object?>, bool)> written;

  setUp(() {
    written = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          return [
            for (final (id, app, read) in [(1, 'a', false), (2, 'a', true), (3, 'b', false), (4, 'a', false)])
              {
                'id': id,
                'packageName': app,
                'title': 'Başlık $id',
                'content': 'Metin $id',
                'timestamp': 1700000000000 + id,
                'isGroupSummary': false,
                'isRead': read,
              },
          ];
        case 'setRead':
          written.add((call.arguments['ids'] as List<Object?>, call.arguments['isRead'] as bool));
          return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets('marks what is on show in one write, and can be taken back', (tester) async {
    final provider = NotificationProvider();
    addTearDown(provider.dispose);
    await tester.runAsync(() => provider.fetchNotifications());
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(
              actions: [
                MarkReadButton(
                  // As if the list had been filtered down to one app.
                  shown: context.watch<NotificationProvider>().allNotifications.where((n) => n.packageName == 'a'),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    List<int> unread() => [for (final n in provider.allNotifications) if (!n.isRead) n.id]..sort();

    await tester.tap(find.byTooltip('Mark all as read'));
    await tester.pumpAndSettle();
    expect(unread(), [3], reason: 'the other app was not on show');
    expect(written.single.$2, isTrue);
    expect(written.single.$1, unorderedEquals([1, 4]));
    expect(find.text('2 marked as read'), findsOneWidget);
    expect(find.byType(IconButton), findsNothing, reason: 'nothing on show is unread');

    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();
    expect(unread(), [1, 3, 4]);
    expect(written.last.$2, isFalse);
    expect(written.last.$1, unorderedEquals([1, 4]));
    expect(find.byTooltip('Mark all as read'), findsOneWidget);
  });
  testWidgets('leaves time to get to the button with a screen reader', (tester) async {
    for (final (screenReader, seconds) in [(false, 5), (true, 20)]) {
      final provider = NotificationProvider();
      addTearDown(provider.dispose);
      await tester.runAsync(() => provider.fetchNotifications());
      await tester.pumpWidget(ChangeNotifierProvider.value(
        key: UniqueKey(),
        value: provider,
        child: MediaQuery(
          data: MediaQueryData(accessibleNavigation: screenReader),
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                appBar: AppBar(
                  actions: [MarkReadButton(shown: context.watch<NotificationProvider>().allNotifications)],
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mark all as read'));
      await tester.pumpAndSettle();
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).duration, Duration(seconds: seconds));
      await tester.pump(Duration(seconds: seconds + 1));
      await tester.pumpAndSettle();
    }
  });
}
