import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/widgets/notification_detail_sheet.dart';

/// The Undo button of a delete: it must never be on screen once the delete can
/// no longer be undone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  late List<int> deleted;

  setUp(() {
    deleted = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          // Newest first, as the archive is read.
          return [
            for (final id in [1, 2])
              {
                'id': id,
                'packageName': 'com.whatsapp',
                'title': 'Ayşe',
                'content': 'Mesaj $id',
                'timestamp': 1700000000000 - id,
                'isGroupSummary': false,
                'isRead': true,
                'isStarred': false,
              },
          ];
        case 'deleteNotification':
          deleted.add(call.arguments['id'] as int);
          return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  Future<NotificationProvider> deleteFirst(WidgetTester tester) async {
    final provider = NotificationProvider();
    addTearDown(provider.dispose);
    await tester.runAsync(() => provider.fetchNotifications());
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => NotificationDetailSheet.deleteWithUndo(
              ScaffoldMessenger.of(context),
              provider,
              1,
              AppLocalizations.of(context)!,
            ),
            child: const Text('delete'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('UNDO'), findsOneWidget);
    return provider;
  }

  testWidgets('goes away on its own, while the delete can still be undone', (tester) async {
    final provider = await deleteFirst(tester);

    // Step by step, as the snackbar's own timer only starts once it is in.
    for (var i = 0; i < 44 && find.text('UNDO').evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('UNDO'), findsNothing);
    expect(provider.isPendingDelete(1), isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(provider.isPendingDelete(1), isFalse);
    expect(deleted, [1]);
  });

  testWidgets('brings the notification back', (tester) async {
    final provider = await deleteFirst(tester);
    expect(provider.allNotifications.map((n) => n.id), [2]);

    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));

    expect(provider.allNotifications.map((n) => n.id), [1, 2]);
    expect(deleted, isEmpty);
  });

  testWidgets('stays longer, and keeps working, with a screen reader on', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final provider = await deleteFirst(tester);

    await tester.pump(const Duration(seconds: 15));
    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();

    expect(provider.allNotifications.map((n) => n.id), [1, 2]);
    await tester.pump(const Duration(seconds: 10));
    expect(deleted, isEmpty);
  });
}
