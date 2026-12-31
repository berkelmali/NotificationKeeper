import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/screens/conversation_screen.dart';
import 'package:app/presentation/screens/conversations_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';

/// The chat list and one open chat, with what real chat apps send: group
/// chats, captions, stickers, emoji on their own and deleted messages.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');

  late List<Map<String, Object?>> stored;
  late List<List<Object?>> markedRead;
  var nextId = 0;

  Map<String, Object?> message(
    String text, {
    String title = 'Ayşe',
    String? sender,
    String? image,
    int at = 1700000000000,
    Duration? deletedAfter,
    bool read = true,
  }) =>
      {
        'id': ++nextId,
        'packageName': 'com.whatsapp',
        'title': title,
        'content': text,
        'timestamp': at + nextId,
        'category': 'msg',
        'isGroupSummary': false,
        'messagingUser': sender ?? title,
        'isRead': read,
        'isStarred': false,
        'imagePath': image,
        'recalledAt': deletedAfter == null ? null : at + nextId + deletedAfter.inMilliseconds,
      };

  setUp(() {
    nextId = 0;
    stored = [];
    markedRead = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          return stored;
        case 'setRead':
          markedRead.add(call.arguments['ids'] as List<Object?>);
          return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  Future<NotificationProvider> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final notifications = NotificationProvider();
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
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
    return notifications;
  }

  Future<NotificationProvider> openChat(WidgetTester tester, [String title = 'Ayşe']) =>
      pump(tester, ConversationScreen(packageName: 'com.whatsapp', title: title));

  /// The picture frames of the messages, not the app icons.
  Finder pictures() => find.byWidgetPredicate((w) => w is Image && w.image is ResizeImage && w.errorBuilder != null);

  group('an open chat', () {
    testWidgets('shows what somebody wrote under their photo', (tester) async {
      stored = [message('📷 Çok güzel çıktı!', image: '/none/a.jpg')];
      await openChat(tester);
      expect(find.text('📷 Çok güzel çıktı!'), findsOneWidget);
    });

    testWidgets('does not repeat "photo" next to the photo, but names one that was not kept', (tester) async {
      stored = [message('📷 Fotoğraf', image: '/none/a.jpg'), message('📷')];
      await openChat(tester);
      // One line, for the photo there is no picture of.
      expect(find.text('📷 Fotoğraf'), findsOneWidget);
      expect(pictures(), findsOneWidget);
    });

    testWidgets('shows a sticker whole and a photo filling its frame', (tester) async {
      stored = [
        message('💟 Çıkartma', image: '/none/a-cutout.png'),
        message('📷 Fotoğraf', image: '/none/b.jpg'),
        // Before 2.0.6 a photo could be kept as PNG.
        message('📷 Fotoğraf', image: '/none/c.png'),
      ];
      await openChat(tester);

      final fits = {
        for (final image in tester.widgetList<Image>(pictures()))
          ((image.image as ResizeImage).imageProvider as FileImage).file.path: image.fit,
      };
      expect(fits, {
        '/none/a-cutout.png': BoxFit.contain,
        '/none/b.jpg': BoxFit.cover,
        '/none/c.png': BoxFit.cover,
      });
      expect(find.text('💟 Çıkartma'), findsNothing);
    });

    testWidgets('leaves a mark where a picture file is gone', (tester) async {
      stored = [message('📷 Fotoğraf', image: '${Directory.systemTemp.path}/not_there.jpg')];
      await tester.runAsync(() async {
        await openChat(tester);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    });

    testWidgets('draws one to three emoji on their own large, and nothing else', (tester) async {
      stored = [message('😂'), message('🇹🇷👨‍👩‍👧‍👦👍🏽'), message('😂😂😂😂'), message('Tamam 👍')];
      await openChat(tester);
      double? size(String text) => tester.widget<Text>(find.text(text)).style?.fontSize;

      expect(size('😂'), 36);
      expect(size('🇹🇷👨‍👩‍👧‍👦👍🏽'), 36);
      expect(size('😂😂😂😂'), lessThan(20));
      expect(size('Tamam 👍'), lessThan(20));
    });

    testWidgets('says how soon a message was deleted', (tester) async {
      stored = [
        message('bir', deletedAfter: const Duration(seconds: 14)),
        message('iki', deletedAfter: const Duration(minutes: 3, seconds: 20)),
        message('üç', deletedAfter: const Duration(hours: 5)),
        message('dört', deletedAfter: const Duration(milliseconds: 200)),
        message('beş', deletedAfter: const Duration(days: 3)),
      ];
      await openChat(tester);
      expect(find.text('Gönderen 14 sn sonra sildi'), findsOneWidget);
      expect(find.text('Gönderen 3 dk sonra sildi'), findsOneWidget);
      expect(find.text('Gönderen 5 sa sonra sildi'), findsOneWidget);
      expect(find.text('Gönderen sildi'), findsNWidgets(2));
    });

    testWidgets('names who writes in a group, once per turn', (tester) async {
      stored = [
        message('Neredesiniz', title: 'Aile: Annem', sender: 'Annem'),
        message('Merak ettim', title: 'Aile: Annem', sender: 'Annem'),
        message('Yoldayız', title: 'Aile (3 mesaj): Babam', sender: 'Babam'),
      ];
      await openChat(tester, 'Aile');
      expect(find.text('Yoldayız'), findsOneWidget);
      expect(find.text('Annem'), findsOneWidget);
      expect(find.text('Babam'), findsOneWidget);
    });

    testWidgets('marks what it shows read, also what arrives while it is open', (tester) async {
      stored = [message('bir', read: false), message('iki'), message('üç', read: false)];
      final notifications = await openChat(tester);
      expect(markedRead.single, unorderedEquals([1, 3]));

      stored = [...stored.map((m) => {...m, 'isRead': true}), message('dört', read: false)];
      await notifications.fetchNotifications(silent: true);
      await tester.pumpAndSettle();
      expect(find.text('dört'), findsOneWidget);
      expect(markedRead.last, [4]);
    });
  });

  group('the chat list', () {
    testWidgets('has one row for a group, with who wrote last', (tester) async {
      stored = [
        message('Neredesiniz', title: 'Aile: Annem', sender: 'Annem'),
        message('Yoldayız', title: 'Aile (2 mesaj): Babam', sender: 'Babam'),
      ];
      await pump(tester, const ConversationsScreen());
      expect(find.text('Aile'), findsOneWidget);
      expect(find.text('Babam: Yoldayız'), findsOneWidget);
    });

    testWidgets('names a photo and a sticker in the reader\'s language, and quotes a caption', (tester) async {
      stored = [
        message('📷 Photo', title: 'Ali', image: '/none/a.jpg'),
        message('Sticker', title: 'Can', image: '/none/b-cutout.png'),
        message('📷 Çok güzel çıktı!', title: 'Ece', image: '/none/c.jpg'),
      ];
      await pump(tester, const ConversationsScreen());
      expect(find.text('Fotoğraf'), findsOneWidget);
      expect(find.text('Çıkartma'), findsOneWidget);
      expect(find.text('📷 Çok güzel çıktı!'), findsOneWidget);
    });

    testWidgets('is searched without minding Turkish letters', (tester) async {
      stored = [message('Işığı kapat', title: 'Ayşe'), message('Tamam', title: 'Mehmet')];
      await pump(tester, const ConversationsScreen());

      await tester.enterText(find.byType(TextField), 'isigi');
      await tester.pumpAndSettle();
      expect(find.text('Ayşe'), findsOneWidget);
      expect(find.text('Mehmet'), findsNothing);

      await tester.enterText(find.byType(TextField), 'AYSE');
      await tester.pumpAndSettle();
      expect(find.text('Ayşe'), findsOneWidget);
    });
  });
}
