import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/screens/chat_photos_screen.dart';
import 'package:app/presentation/screens/conversation_screen.dart';
import 'package:app/presentation/screens/conversations_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/notification_detail_sheet.dart';

/// Finding one message among many: from the chat list, inside a chat, and
/// opening a chat at the message that was meant.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  final l10n = lookupAppLocalizations(const Locale('tr'));

  late List<Map<String, Object?>> stored;
  late List<Object?> markedRead;
  late List<String> openedApps;
  var nextId = 0;

  Map<String, Object?> message(
    String text, {
    String title = 'Ayşe',
    String? sender,
    String? image,
    bool deleted = false,
    bool read = true,
  }) {
    final at = 1700000000000 + 60000 * nextId;
    return {
      'id': ++nextId,
      'packageName': 'com.whatsapp',
      'title': title,
      'content': text,
      'timestamp': at,
      'category': 'msg',
      'isGroupSummary': false,
      'messagingUser': sender ?? title,
      'isRead': read,
      'isStarred': false,
      'imagePath': image,
      'recalledAt': deleted ? at + 5000 : null,
    };
  }

  setUp(() {
    nextId = 0;
    stored = [];
    markedRead = [];
    openedApps = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          return stored;
        case 'setRead':
          markedRead.addAll(call.arguments['ids'] as List<Object?>);
          return true;
        case 'openApp':
          openedApps.add(call.arguments['packageName'] as String);
          return false;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  late NotificationProvider notifications;

  Future<void> pump(WidgetTester tester, Widget screen, {TransitionBuilder? builder}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    notifications = NotificationProvider();
    await notifications.fetchNotifications();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: notifications),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: builder,
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }

  ConversationScreen chat({String title = 'Ayşe', int? messageId, String query = ''}) =>
      ConversationScreen(packageName: 'com.whatsapp', title: title, messageId: messageId, query: query);

  Future<void> searchFor(WidgetTester tester, String query) async {
    await tester.tap(find.byTooltip(l10n.chatSearchAction));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), query);
    await tester.pumpAndSettle();
  }

  /// Where the middle of a message is on the screen, from 0 (top) to 1.
  double height(WidgetTester tester, String text) => tester.getCenter(find.text(text)).dy / (2400 / 2.75);

  /// A chat of [count] messages, "Mesaj 1" and so on, of which [about] is
  /// about something else.
  void fill(int count, {int about = 0, String saying = 'Anahtarı masaya bıraktım'}) {
    stored = [for (var i = 1; i <= count; i++) message(i == about ? saying : 'Mesaj $i')];
  }

  group('the chat list', () {
    testWidgets('shows the message a search found, and opens the chat there', (tester) async {
      fill(300, about: 40);
      stored.addAll([message('Tamam', title: 'Mehmet'), message('Masa ne renk?', title: 'Can')]);
      await pump(tester, const ConversationsScreen());
      expect(find.text('Mesaj 300'), findsOneWidget, reason: 'the last thing said, without a search');

      await tester.enterText(find.byType(TextField), 'MASAYA');
      await tester.pumpAndSettle();
      expect(find.text('Anahtarı masaya bıraktım'), findsOneWidget);
      expect(find.text('Mehmet'), findsNothing);
      expect(find.text('Can'), findsNothing);

      await tester.tap(find.text('Ayşe'));
      await tester.pumpAndSettle();
      expect(find.byType(ConversationScreen), findsOneWidget);
      expect(height(tester, 'Anahtarı masaya bıraktım'), inInclusiveRange(0.35, 0.7));
      expect(find.text('Mesaj 39'), findsOneWidget);
      expect(find.text('Mesaj 41'), findsOneWidget);
    });

    testWidgets('finds a chat by its name without pointing at a message', (tester) async {
      fill(100);
      await pump(tester, const ConversationsScreen());
      await tester.enterText(find.byType(TextField), 'ayse');
      await tester.pumpAndSettle();
      expect(find.text('Mesaj 100'), findsOneWidget);

      await tester.tap(find.text('Ayşe'));
      await tester.pumpAndSettle();
      expect(height(tester, 'Mesaj 100'), greaterThan(0.85), reason: 'at the end, as ever');
    });
  });

  group('a chat', () {
    testWidgets('is searched, and shows what was found among what was said around it', (tester) async {
      fill(200, about: 60);
      await pump(tester, chat());
      expect(height(tester, 'Mesaj 200'), greaterThan(0.85));

      await searchFor(tester, 'masaya');
      expect(find.text(l10n.chatSearchCount(1)), findsOneWidget);
      expect(find.text('Mesaj 200'), findsNothing);

      await tester.tap(find.text('Anahtarı masaya bıraktım'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(height(tester, 'Anahtarı masaya bıraktım'), inInclusiveRange(0.35, 0.7));
      expect(find.text('Mesaj 59'), findsOneWidget);
      expect(find.text('Mesaj 61'), findsOneWidget);

      // The search is still there to go on with.
      await tester.tap(find.byTooltip(l10n.chatSearchAction));
      await tester.pumpAndSettle();
      expect(find.text(l10n.chatSearchCount(1)), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.selection,
          const TextSelection(baseOffset: 0, extentOffset: 6));
    });

    testWidgets('says so when it has nothing of the kind', (tester) async {
      fill(3);
      await pump(tester, chat());
      await searchFor(tester, ' zürafa ');
      expect(find.text(l10n.chatSearchNone('zürafa')), findsOneWidget);
      expect(find.text('Mesaj 3'), findsNothing);
    });

    testWidgets('names who wrote each message found in a group, and finds them by name', (tester) async {
      stored = [
        message('Neredesiniz', title: 'Aile: Annem', sender: 'Annem'),
        message('Yolda mısınız', title: 'Aile: Annem', sender: 'Annem'),
        message('Yoldayız', title: 'Aile: Babam', sender: 'Babam'),
      ];
      await pump(tester, chat(title: 'Aile'));
      expect(find.text('Annem'), findsOneWidget, reason: 'once per turn in the chat itself');
      await searchFor(tester, 'annem');
      expect(find.text('Annem'), findsNWidgets(2));
      expect(find.text('Yoldayız'), findsNothing);
    });

    testWidgets('is left by Back only after its search', (tester) async {
      fill(100, about: 90);
      await pump(tester, Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => chat())),
            child: const Text('aç'),
          ),
        ),
      ));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 1500));
      await tester.pumpAndSettle();
      final read = tester.getCenter(find.textContaining('Mesaj').first);
      final left = tester.widget<Text>(find.textContaining('Mesaj').first).data!;

      await searchFor(tester, 'masaya');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ConversationScreen), findsOneWidget);
      expect(tester.getCenter(find.text(left)), read, reason: 'where it was scrolled to before the search');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ConversationScreen), findsNothing);
    });

    testWidgets('opens at any of its messages without empty space around it', (tester) async {
      fill(120);
      for (final (id, from, to) in [(1, 0.0, 0.35), (4, 0.0, 0.6), (60, 0.35, 0.7), (118, 0.5, 1.0), (120, 0.85, 1.0)]) {
        await pump(tester, Container(key: UniqueKey(), child: chat(messageId: id)));
        expect(height(tester, 'Mesaj $id'), inInclusiveRange(from, to), reason: 'message $id');
        final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
        expect(position.pixels, inInclusiveRange(position.minScrollExtent, position.maxScrollExtent));
      }
    });

    testWidgets('that fits on the screen opens the way it always does', (tester) async {
      fill(3);
      await pump(tester, chat());
      final usual = tester.getCenter(find.text('Mesaj 3'));
      await pump(tester, Container(key: UniqueKey(), child: chat(messageId: 1)));
      expect(tester.getCenter(find.text('Mesaj 3')), usual);
    });

    testWidgets('opens at its end when the message is gone', (tester) async {
      fill(120);
      await pump(tester, chat(messageId: 999));
      expect(height(tester, 'Mesaj 120'), greaterThan(0.85));
    });

    testWidgets('tints the message it was opened at for a moment', (tester) async {
      fill(3);
      await pump(tester, chat(messageId: 2));
      Color? bubble(String text) => tester
          .widget<Material>(find.ancestor(of: find.text(text), matching: find.byType(Material)).first)
          .color;
      expect(bubble('Mesaj 2'), isNot(bubble('Mesaj 1')));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(bubble('Mesaj 2'), bubble('Mesaj 1'));
    });

    testWidgets('is not marked read while the lock is over it', (tester) async {
      stored = [message('Merhaba', read: false)];
      final locked = ValueNotifier(true);
      await pump(
        tester,
        chat(),
        builder: (_, app) => ValueListenableBuilder(
          valueListenable: locked,
          builder: (_, on, child) => Offstage(offstage: on, child: TickerMode(enabled: !on, child: child!)),
          child: app,
        ),
      );
      expect(markedRead, isEmpty);
      locked.value = false;
      await tester.pumpAndSettle();
      expect(markedRead, [1]);
    });
  });

  group('what a chat offers', () {
    testWidgets('its photos, the latest first, the deleted ones marked', (tester) async {
      stored = [
        message('📷 Fotoğraf', image: '/none/a.jpg'),
        message('Tamam'),
        message('📷 Fotoğraf', image: '/none/b.jpg', deleted: true),
      ];
      await pump(tester, chat());
      await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.chatPhotoCount(2)));
      await tester.pumpAndSettle();

      expect(find.byType(ChatPhotosScreen), findsOneWidget);
      final files = [
        for (final image in tester.widgetList<Image>(
          find.descendant(of: find.byType(ChatPhotosScreen), matching: find.byType(Image)),
        ))
          ((image.image as ResizeImage).imageProvider as FileImage).file.path,
      ];
      expect(files, ['/none/b.jpg', '/none/a.jpg']);
      expect(find.byIcon(Icons.undo_rounded), findsOneWidget);
    });

    testWidgets('no photos where there are none', (tester) async {
      fill(2);
      await pump(tester, chat());
      await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
      await tester.pumpAndSettle();
      expect(find.text(l10n.chatPhotoCount(0)), findsNothing);
      expect(find.text(l10n.chatShareAction), findsOneWidget);
    });

    testWidgets('the app it is from, and says when that is gone', (tester) async {
      fill(2);
      await pump(tester, chat());
      await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.openAppAction('WhatsApp')));
      await tester.pumpAndSettle();
      expect(openedApps, ['com.whatsapp']);
      expect(find.text(l10n.appNotOpened('WhatsApp')), findsOneWidget);
    });
  });

  testWidgets('a message leads to its chat from its details, but not from the chat itself', (tester) async {
    fill(120, about: 30);
    await pump(tester, Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => NotificationDetailSheet.show(
            context,
            notifications.allNotifications.firstWhere((n) => n.id == 30),
          ),
          child: const Text('aç'),
        ),
      ),
    ));
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.showInChatAction));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationDetailSheet), findsNothing);
    expect(height(tester, 'Anahtarı masaya bıraktım'), inInclusiveRange(0.35, 0.7));

    await tester.tap(find.text('Anahtarı masaya bıraktım'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationDetailSheet), findsOneWidget);
    expect(find.text(l10n.showInChatAction), findsNothing);
  });
}
