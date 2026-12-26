import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/screens/conversation_screen.dart';
import 'package:app/presentation/screens/photo_viewer_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/kept_picture.dart';
import 'package:app/presentation/widgets/notification_detail_sheet.dart';

/// Reading a chat while it goes on: the reader keeps their place, and what they
/// have not seen stays unread.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  final l10n = lookupAppLocalizations(const Locale('tr'));

  late List<Map<String, Object?>> stored;
  late Set<Object?> markedRead;
  late NotificationProvider notifications;

  Map<String, Object?> message(int id, {String? text, String? image, bool read = true}) => {
        'id': id,
        'packageName': 'com.whatsapp',
        'title': 'Ayşe',
        'content': text ?? 'Mesaj $id',
        'timestamp': 1700000000000 + 60000 * id,
        'category': 'msg',
        'isGroupSummary': false,
        'messagingUser': 'Ayşe',
        'isRead': read,
        'isStarred': false,
        'imagePath': image,
      };

  setUp(() {
    markedRead = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          return stored;
        case 'setRead':
          markedRead.addAll(call.arguments['ids'] as List<Object?>);
          return true;
        case 'deleteNotification':
          return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  /// Opens a chat of [count] messages, those after [readUpTo] unread.
  Future<void> open(
    WidgetTester tester, {
    int count = 120,
    int? readUpTo,
    int? at,
    Brightness brightness = Brightness.light,
    List<Map<String, Object?>>? messages,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    stored = messages ?? [for (var id = 1; id <= count; id++) message(id, read: id <= (readUpTo ?? count))];
    notifications = NotificationProvider();
    await notifications.fetchNotifications();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: notifications),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ConversationScreen(packageName: 'com.whatsapp', title: 'Ayşe', messageId: at),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> arrives(WidgetTester tester, Map<String, Object?> message) async {
    // Android's side also knows what has been read by now.
    stored = [
      for (final m in stored) {...m, 'isRead': m['isRead'] == true || markedRead.contains(m['id'])},
      message,
    ];
    await notifications.fetchNotifications(silent: true);
    await tester.pumpAndSettle();
  }

  final toLatest = find.byType(FloatingActionButton);

  /// Where the middle of a message is on the screen, from 0 (top) to 1.
  double height(WidgetTester tester, String text) => tester.getCenter(find.text(text)).dy / (2400 / 2.75);

  /// A message in the middle of the screen, and where it is.
  (String, Offset) middle(WidgetTester tester) {
    final texts = find.textContaining('Mesaj ');
    for (var i = 0; i < texts.evaluate().length; i++) {
      final at = tester.getCenter(texts.at(i));
      if (at.dy > 300 && at.dy < 500) return (tester.widget<Text>(texts.at(i)).data!, at);
    }
    fail('nothing in the middle of the screen');
  }

  for (final at in [null, 120]) {
    testWidgets('at the end of the chat a new message is there to be seen (opened at $at)', (tester) async {
      await open(tester, at: at);
      expect(toLatest, findsNothing);
      for (var id = 121; id <= 123; id++) {
        await arrives(tester, message(id, read: false));
        expect(height(tester, 'Mesaj $id'), inInclusiveRange(0.85, 1), reason: 'message $id');
        expect(markedRead, contains(id));
      }
      expect(toLatest, findsNothing);
    });
  }

  testWidgets('and also after coming back to the end from further up', (tester) async {
    await open(tester, at: 60);
    for (var i = 0; i < 15; i++) {
      await tester.fling(find.byType(CustomScrollView), const Offset(0, -700), 4000);
      await tester.pumpAndSettle();
    }
    expect(height(tester, 'Mesaj 120'), inInclusiveRange(0.85, 1));
    await arrives(tester, message(121, read: false));
    expect(height(tester, 'Mesaj 121'), inInclusiveRange(0.85, 1));
    expect(markedRead, contains(121));
  });

  testWidgets('what is further down stays unread until it is seen', (tester) async {
    await open(tester, readUpTo: 40, at: 60);
    expect(markedRead, contains(60));
    expect(markedRead, containsAll([for (var id = 41; id <= 60; id++) id]), reason: 'what came before it');
    final seen = markedRead.cast<int>().reduce((a, b) => a > b ? a : b);
    expect(find.text('Mesaj $seen'), findsOneWidget);
    expect(height(tester, 'Mesaj $seen'), lessThan(1.05), reason: 'the last one that is at least partly on the screen');
    expect(find.descendant(of: find.byType(Badge), matching: find.text('${120 - seen}')), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final later = markedRead.cast<int>().reduce((a, b) => a > b ? a : b);
    expect(later, greaterThan(seen + 2));
    expect(later, lessThan(seen + 12));

    await tester.tap(toLatest);
    await tester.pumpAndSettle();
    expect(height(tester, 'Mesaj 120'), inInclusiveRange(0.85, 1));
    expect(markedRead, hasLength(80));
    expect(toLatest, findsNothing);
  });

  testWidgets('who reads further up keeps their place, and is told what came', (tester) async {
    for (final at in [null, 50]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, at: at);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
      await tester.pumpAndSettle();
      final (text, place) = middle(tester);
      markedRead.clear();
      await arrives(tester, message(121, read: false));
      await arrives(tester, message(122, read: false));
      expect(tester.getCenter(find.text(text)), place, reason: 'opened at $at');
      expect(markedRead, isEmpty);
      expect(find.descendant(of: find.byType(Badge), matching: find.text('2')), findsOneWidget);
      expect(find.byTooltip('${l10n.chatToLatest}, ${l10n.chatUnreadCount(2)}'), findsOneWidget);
      await tester.tap(toLatest);
      await tester.pumpAndSettle();
      expect(height(tester, 'Mesaj 122'), inInclusiveRange(0.85, 1));
      expect(markedRead, {121, 122});
    }
  });

  testWidgets('a short chat keeps the reader\'s place just the same', (tester) async {
    await open(tester, count: 20);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 250));
    await tester.pumpAndSettle();
    final (text, place) = middle(tester);
    for (var id = 21; id <= 27; id++) {
      await arrives(tester, message(id, read: false));
      expect(tester.getCenter(find.text(text)), place, reason: 'message $id arrived');
    }
    expect(markedRead, isEmpty);

    // Up there everything is deleted: the screen shows what is left.
    for (var id = 1; id <= 20; id++) {
      notifications.deleteWithUndo(id);
    }
    await tester.pumpAndSettle();
    middle(tester);
    await notifications.flushPendingDeletes();
    await tester.pumpAndSettle();
    await arrives(tester, message(28, read: false));
    if (toLatest.evaluate().isNotEmpty) await tester.tap(toLatest);
    await tester.pumpAndSettle();
    expect(height(tester, 'Mesaj 28'), inInclusiveRange(0.85, 1));
    expect(markedRead, containsAll([for (var id = 21; id <= 28; id++) id]));
  });

  testWidgets('when much of a short chat goes at once, the reader stays up there', (tester) async {
    await open(tester, count: 22);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    for (var id = 23; id <= 32; id++) {
      await arrives(tester, message(id, read: false));
    }
    expect(markedRead, isEmpty);
    for (var id = 1; id <= 16; id++) {
      notifications.deleteWithUndo(id);
    }
    await tester.pumpAndSettle();
    expect(height(tester, 'Mesaj 17'), lessThan(0.3), reason: 'the first one left is at the top');
    final seen = markedRead.isEmpty ? 22 : markedRead.cast<int>().reduce((a, b) => a > b ? a : b);
    expect(height(tester, 'Mesaj $seen'), lessThan(1.05));
    expect(seen, lessThan(32), reason: 'the end is out of sight');
    expect(toLatest, findsOneWidget);
    await notifications.flushPendingDeletes();
  });

  testWidgets('of two messages that look the same, both are seen', (tester) async {
    await open(tester, count: 40);
    Map<String, Object?> same(int id) => {...message(id, text: 'Tamam', read: false), 'timestamp': 1700000000000 + 60000 * 41};
    await arrives(tester, same(41));
    expect(markedRead, {41});
    await arrives(tester, same(42));
    expect(markedRead, {41, 42});
  });

  testWidgets('a message that comes in under a photo, or under the details, is unread until they close', (tester) async {
    await open(tester, messages: [message(1), message(2, text: '📷 Fotoğraf', image: '/none/a.jpg')]);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    await tester.tap(find.byType(KeptPictureButton));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewerScreen), findsOneWidget);
    await arrives(tester, message(3, read: false));
    expect(markedRead, isEmpty);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(markedRead, {3});

    await tester.tap(find.text('Mesaj 1'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationDetailSheet), findsOneWidget);
    await arrives(tester, message(4, read: false));
    expect(markedRead, {3});
    navigator.pop();
    await tester.pumpAndSettle();
    expect(markedRead, {3, 4});
  });

  testWidgets('and so is one that comes in under what a search found', (tester) async {
    await open(tester, count: 30);
    await tester.tap(find.byTooltip(l10n.chatSearchAction));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mesaj 7');
    await tester.pumpAndSettle();
    await arrives(tester, message(31, read: false));
    expect(markedRead, isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(markedRead, {31});
  });

  testWidgets('deleting the message the chat was opened at moves nothing else', (tester) async {
    await open(tester, at: 60);
    final before = height(tester, 'Mesaj 59');
    notifications.deleteWithUndo(60);
    await tester.pumpAndSettle();
    expect(find.text('Mesaj 60'), findsNothing);
    expect(height(tester, 'Mesaj 59'), closeTo(before, 0.1));
    expect(find.text('Mesaj 61'), findsOneWidget);
    notifications.undoDelete(60);
    await tester.pumpAndSettle();
    expect(height(tester, 'Mesaj 60'), inInclusiveRange(0.35, 0.7));
    // With everything up to there gone, the screen is still full of messages.
    for (var id = 1; id <= 60; id++) {
      notifications.deleteWithUndo(id);
    }
    await tester.pumpAndSettle();
    middle(tester);
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(position.pixels, inInclusiveRange(position.minScrollExtent, position.maxScrollExtent));
    await notifications.flushPendingDeletes();
  });

  testWidgets('a message taller than the screen opens at its beginning', (tester) async {
    final long = [for (var line = 1; line <= 80; line++) 'Satır $line'].join('\n');
    await open(
      tester,
      at: 40,
      messages: [for (var id = 1; id <= 80; id++) message(id, text: id == 40 ? long : null)],
    );
    final top = tester.getTopLeft(find.text(long)).dy;
    expect(top, inInclusiveRange(kToolbarHeight, 200));
    expect(tester.getSize(find.text(long)).height, greaterThan(2400 / 2.75));
  });

  for (final brightness in Brightness.values) {
    testWidgets('the way down can be read and tapped (${brightness.name})', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, readUpTo: 40, at: 60, brightness: brightness);
      expect(toLatest, findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
