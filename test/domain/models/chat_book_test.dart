import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/domain/models/chat_book.dart';
import 'package:app/domain/models/conversation.dart';
import 'package:app/domain/models/notification_model.dart';

/// How the user arranged their chats, and what that makes of the archive.
void main() {
  final whatsApp = Conversation.keyFor('com.whatsapp', 'Ayşe');
  final telegram = Conversation.keyFor('org.telegram.messenger', 'Ayşe Yılmaz');
  final sms = Conversation.keyFor('com.android.mms', '+90 532 123 45 67');
  final family = Conversation.keyFor('com.whatsapp', 'Aile');

  group('ChatBook', () {
    test('a name is given and taken back', () {
      final book = const ChatBook().named(whatsApp, '  Ablam ');
      expect(book.names, {whatsApp: 'Ablam'});
      expect(book.named(whatsApp, ' ').names, isEmpty);
    });

    test('merging goes on top of merging, whichever way round', () {
      final book = const ChatBook().merged(telegram, sms).merged(whatsApp, telegram);
      expect(book.partOf, {sms: whatsApp, telegram: whatsApp});
      // Said of a part, it means the whole chat.
      expect(const ChatBook().merged(whatsApp, telegram).merged(telegram, sms).partOf, book.partOf);
      expect(book.merged(sms, whatsApp).partOf, book.partOf, reason: 'they are one already');
      expect(book.separated(whatsApp).partOf, isEmpty);
      expect(book.mergedAs(const ChatBook().merged(whatsApp, sms)).partOf, {sms: whatsApp});
    });

    test('goes into a backup and comes back', () {
      final book = const ChatBook()
          .named(whatsApp, 'Ablam')
          .merged(whatsApp, telegram)
          .withPinned(whatsApp, true)
          .withHidden(family, true);
      final back = ChatBook.fromJson(jsonDecode(jsonEncode(book.toJson())));
      expect(back.toJson(), book.toJson());
    });

    test('takes a backup on top of what is there', () {
      final here = const ChatBook().named(whatsApp, 'Ayşe abla').named(family, 'Bizimkiler').merged(sms, whatsApp);
      final backup = const ChatBook().named(whatsApp, 'Ablam').merged(whatsApp, telegram).withHidden(family, true);
      final both = here.plus(backup);
      expect(both.names, {whatsApp: 'Ablam', family: 'Bizimkiler'});
      expect(both.partOf, {whatsApp: sms, telegram: sms}, reason: 'all three are one chat');
      expect(both.hidden, {family});
    });

    test('reads nothing into what it does not know, nor merges in a circle', () {
      for (final odd in [null, 3, 'x', <String, Object>{}, {'names': 5, 'partOf': [], 'pinned': 'a', 'hidden': {}}]) {
        expect(ChatBook.fromJson(odd).toJson(), const ChatBook().toJson(), reason: '$odd');
      }
      final book = ChatBook.fromJson({
        'names': {whatsApp: 7, 'no app': 'x', family: 'Bizimkiler'},
        'partOf': {whatsApp: telegram, telegram: whatsApp, sms: 'no app'},
        'pinned': [whatsApp, 4, 'no app'],
      });
      expect(book.names, {family: 'Bizimkiler'});
      expect(book.partOf, {whatsApp: telegram});
      expect(book.pinned, {whatsApp});
    });
  });

  group('Conversation.group with a book', () {
    NotificationModel n(int id, String key, String text, {int? at, String? sender}) {
      final [app, title] = key.split(ChatBook.separator);
      return NotificationModel(
        id: id,
        packageName: app,
        title: title,
        content: text,
        timestamp: at ?? id,
        category: 'msg',
        isGroupSummary: false,
        messagingUser: sender ?? title,
      );
    }

    final archive = [
      n(1, whatsApp, 'bir'),
      n(2, telegram, 'iki'),
      n(3, sms, 'üç'),
      n(4, whatsApp, 'dört'),
      n(5, family, 'beş', sender: 'Annem'),
      n(6, family, 'altı', sender: 'Babam'),
    ];
    List<Conversation> chats(ChatBook book) => Conversation.group(archive, book);

    test('leaves everything as it is without one', () {
      expect(chats(const ChatBook()).map((c) => c.name), ['Aile', 'Ayşe', '+90 532 123 45 67', 'Ayşe Yılmaz']);
      expect(chats(const ChatBook()).any((c) => c.isMerged || c.isPinned || c.isHidden), isFalse);
    });

    test('shows merged chats as one, in the order things were said', () {
      final book = const ChatBook().merged(whatsApp, telegram).merged(whatsApp, sms).named(whatsApp, 'Ablam');
      final chat = chats(book).last;
      expect(chats(book), hasLength(2));
      expect((chat.name, chat.title, chat.key), ('Ablam', 'Ayşe', whatsApp));
      expect(chat.messages.map((m) => m.content), ['bir', 'iki', 'üç', 'dört']);
      expect(chat.isMerged, isTrue);
      expect(chat.packages, ['com.whatsapp', 'org.telegram.messenger', 'com.android.mms']);
      expect(chat.parts.map((p) => p.title), ['Ayşe', 'Ayşe Yılmaz', '+90 532 123 45 67']);
      expect(chat.isGroup, isFalse, reason: 'one person, called something else in every app');
      expect(chat.senderOf(chat.latest), isNull);
      for (final name in ['ablam', 'ayse', 'yilmaz', '532']) {
        expect(chat.isCalled(name), isTrue, reason: name);
      }
      expect(chat.isCalled('annem'), isFalse);
    });

    test('stands by its own name when only a part of it has messages', () {
      final chat = Conversation.group([archive[1]], const ChatBook().merged(whatsApp, telegram)).single;
      expect((chat.key, chat.name), (whatsApp, 'Ayşe'));
      expect(chat.packages, ['com.whatsapp', 'org.telegram.messenger']);
    });

    test('puts pinned chats first, and says which are hidden', () {
      final book = const ChatBook().withPinned(telegram, true).withPinned(sms, true).withHidden(family, true);
      expect(chats(book).map((c) => c.key), [sms, telegram, family, whatsApp]);
      expect(chats(book).where((c) => c.isHidden).map((c) => c.key), [family]);
      expect(chats(book.withPinned(sms, false)).first.key, telegram);
    });
  });
}
