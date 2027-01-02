import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/screens/conversation_screen.dart';
import 'package:app/presentation/screens/conversations_screen.dart';
import 'package:app/presentation/screens/merge_chat_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/chat_arrange_sheet.dart';

/// What the user makes of their chats: names, merged people, pins, hidden ones.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  final l10n = lookupAppLocalizations(const Locale('tr'));

  Map<String, Object?> message(int id, String app, String title, String text, {String? sender, bool deleted = false}) => {
        'id': id,
        'packageName': app,
        'title': title,
        'content': text,
        'timestamp': 1700000000000 + 60000 * id,
        'category': 'msg',
        'isGroupSummary': false,
        'messagingUser': sender ?? title,
        'isRead': false,
        'recalledAt': deleted ? 1700000000000 + 60000 * id + 5000 : null,
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          return [
            message(1, 'com.whatsapp', 'Ayşe', 'Geldim'),
            message(2, 'org.telegram.messenger', 'Ayşe Yılmaz', 'Adres: maps.app.goo.gl/xyz'),
            message(3, 'com.whatsapp', 'Ayşe', 'Kapıdayım', deleted: true),
            message(4, 'com.whatsapp', 'Mehmet', 'Toplantı ertelendi'),
            message(5, 'com.whatsapp', 'Aile: Annem', 'Neredesiniz?', sender: 'Annem'),
          ];
        case 'setRead':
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
    await notifications.loadBook();
    await notifications.fetchNotifications();
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider.value(value: notifications),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ConversationsScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// The names in the list, from the top down.
  List<String> listed(WidgetTester tester) {
    final names = {
      for (final name in ['Ayşe', 'Ablam', 'Ayşe Yılmaz', 'Mehmet', 'Aile'])
        if (find.text(name).hitTestable().evaluate().isNotEmpty) name: tester.getTopLeft(find.text(name).first).dy,
    };
    return names.keys.toList()..sort((a, b) => names[a]!.compareTo(names[b]!));
  }

  /// Presses a chat until its sheet opens, and picks [action] there.
  Future<void> arrange(WidgetTester tester, String chat, String action) async {
    await tester.longPress(find.text(chat));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(ChatArrangeSheet), matching: find.text(action)));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('a chat without a deleted message says when one can be seen', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Mehmet'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('${l10n.chatDeletedMessages} (0)'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.chatNoneDeletedBody), findsOneWidget);
  });

  testWidgets('a chat goes by the name it is given, and is still found by its own', (tester) async {
    await pump(tester);
    await arrange(tester, 'Ayşe', l10n.chatRenameAction);
    expect(find.text(l10n.chatRenameHint('Ayşe')), findsOneWidget);
    final name = tester.widget<TextField>(find.byType(TextField).last).controller!;
    expect(name.selection.textInside(name.text), 'Ayşe', reason: 'typing replaces it');
    await tester.enterText(find.byType(TextField).last, 'Ablam');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(listed(tester), ['Aile', 'Mehmet', 'Ablam', 'Ayşe Yılmaz']);

    await tester.tap(find.text('Ablam'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Ablam')), findsOneWidget);
    await back(tester);

    // The next time the app starts it is still called that.
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'ayse');
    await tester.pumpAndSettle();
    expect(listed(tester), ['Ablam', 'Ayşe Yılmaz']);
    // The keyboard goes with the search, and does not come back with it.
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('Ablam'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    await back(tester);
    await back(tester);
    expect(listed(tester), ['Ablam', 'Ayşe Yılmaz']);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    await arrange(tester, 'Ablam', l10n.chatRenameAction);
    await tester.enterText(find.byType(TextField).last, '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(listed(tester), contains('Ayşe'));
    expect(notifications.book.names, isEmpty);
  });

  testWidgets('a pinned chat stays on top', (tester) async {
    await pump(tester);
    final handle = tester.ensureSemantics();
    await arrange(tester, 'Ayşe Yılmaz', l10n.chatPinAction);
    expect(listed(tester), ['Ayşe Yılmaz', 'Aile', 'Mehmet', 'Ayşe']);
    expect(find.bySemanticsLabel(RegExp('Ayşe Yılmaz, .*${l10n.chatPinned}')), findsOneWidget);
    await arrange(tester, 'Ayşe Yılmaz', l10n.chatUnpinAction);
    expect(listed(tester).last, 'Ayşe Yılmaz');
    handle.dispose();
  });

  testWidgets('two chats with one person become one, and two again', (tester) async {
    await pump(tester);
    await arrange(tester, 'Ayşe', l10n.chatMergeAction);
    final picker = find.byType(MergeChatScreen);
    Finder choice(String name) => find.descendant(of: picker, matching: find.text(name));
    expect(choice('Ayşe'), findsNothing, reason: 'not with itself');
    // Who is called alike comes first, before those who wrote later.
    expect(tester.getTopLeft(choice('Ayşe Yılmaz')).dy, lessThan(tester.getTopLeft(choice('Aile')).dy));
    await tester.enterText(find.descendant(of: picker, matching: find.byType(TextField)), 'yilmaz');
    await tester.pumpAndSettle();
    expect(choice('Aile'), findsNothing);
    await tester.tap(choice('Ayşe Yılmaz'));
    await tester.pumpAndSettle();
    expect(listed(tester), ['Aile', 'Mehmet', 'Ayşe']);
    expect(find.text(l10n.chatMerged('Ayşe Yılmaz', 'Ayşe')), findsOneWidget);

    await tester.tap(find.text('Ayşe'));
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp, Telegram · ${l10n.chatMessageCount(3)}'), findsOneWidget);
    double at(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(at('Geldim'), lessThan(at('Adres: maps.app.goo.gl/xyz')));
    expect(at('Adres: maps.app.goo.gl/xyz'), lessThan(at('Kapıdayım')));
    expect(find.text('Telegram ·'), findsOneWidget);
    expect(find.text('WhatsApp ·'), findsNWidgets(2));
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    expect(find.text(l10n.openAppAction('WhatsApp')), findsOneWidget);
    expect(find.text(l10n.openAppAction('Telegram')), findsOneWidget);
    await back(tester);
    await back(tester);

    // An alert about any of its messages leads there as well.
    expect(notifications.chatWith(2)!.name, 'Ayşe');

    await tester.tap(find.text(l10n.undoAction));
    await tester.pumpAndSettle();
    expect(listed(tester), ['Aile', 'Mehmet', 'Ayşe', 'Ayşe Yılmaz']);

    unawaited(notifications.arrangeChats(notifications.book.merged(
      notifications.chatWith(1)!.key,
      notifications.chatWith(2)!.key,
    )));
    await tester.pumpAndSettle();
    await arrange(tester, 'Ayşe', l10n.chatSeparateAction);
    expect(listed(tester), ['Aile', 'Mehmet', 'Ayşe', 'Ayşe Yılmaz']);
    await tester.tap(find.text(l10n.undoAction));
    await tester.pumpAndSettle();
    expect(listed(tester), ['Aile', 'Mehmet', 'Ayşe']);
  });

  testWidgets('a hidden chat is out of the way, but not out of reach', (tester) async {
    await pump(tester);
    await arrange(tester, 'Aile', l10n.chatHideAction);
    expect(listed(tester), ['Mehmet', 'Ayşe', 'Ayşe Yılmaz']);
    expect(find.text(l10n.chatHidden('Aile')), findsOneWidget);

    // At the end of the list ...
    await tester.tap(find.text(l10n.chatsHiddenCount(1)));
    await tester.pumpAndSettle();
    expect(listed(tester), ['Mehmet', 'Ayşe', 'Ayşe Yılmaz', 'Aile']);
    await tester.tap(find.text(l10n.chatsHiddenCount(1)));
    await tester.pumpAndSettle();
    expect(listed(tester), isNot(contains('Aile')));

    // ... and in a search, but not in the count of what "all" are read.
    await tester.enterText(find.byType(TextField), 'nerede');
    await tester.pumpAndSettle();
    expect(listed(tester), ['Aile']);
    expect(find.text(l10n.chatsHiddenCount(1)), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.markAllReadAction));
    await tester.pumpAndSettle();
    expect(notifications.chatWith(5)!.unreadCount, 1);
    expect(notifications.chatWith(4)!.unreadCount, 0);

    await tester.tap(find.text(l10n.chatsHiddenCount(1)));
    await tester.pumpAndSettle();
    await arrange(tester, 'Aile', l10n.chatUnhideAction);
    expect(listed(tester).first, 'Aile');
    expect(find.text(l10n.chatsHiddenCount(1)), findsNothing);
  });

  testWidgets('with every chat hidden the list says how many there are', (tester) async {
    await pump(tester);
    var book = notifications.book;
    for (final chat in notifications.conversations) {
      book = book.withHidden(chat.key, true);
    }
    await notifications.arrangeChats(book);
    await tester.pumpAndSettle();
    expect(listed(tester), isEmpty);
    expect(find.text(l10n.chatsHiddenCount(4)), findsOneWidget);
  });

  testWidgets('what was deleted, and what has a link, can be seen on its own', (tester) async {
    await pump(tester);
    unawaited(notifications.arrangeChats(notifications.book.merged(
      notifications.chatWith(1)!.key,
      notifications.chatWith(2)!.key,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe'));
    await tester.pumpAndSettle();
    for (final (list, shown) in [
      (l10n.chatDeletedMessages, 'Kapıdayım'),
      (l10n.chatLinks, 'Adres: maps.app.goo.gl/xyz'),
    ]) {
      await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('$list (1)'));
      await tester.pumpAndSettle();
      expect(find.text(list), findsOneWidget);
      expect(find.text(shown), findsOneWidget);
      expect(find.text('Geldim'), findsNothing);
      // Back leads to the chat, and so does a message.
      await back(tester);
      expect(find.text('Geldim'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('$list (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(shown));
      await tester.pumpAndSettle();
      expect(find.text('Geldim'), findsOneWidget);
      expect(find.text(shown), findsOneWidget);
      expect(find.byType(ConversationScreen), findsOneWidget);
    }
  });
}
