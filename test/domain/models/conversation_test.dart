import 'package:flutter_test/flutter_test.dart';
import 'package:app/domain/models/conversation.dart';
import 'package:app/domain/models/notification_model.dart';

NotificationModel n(
  int id, {
  String pkg = 'com.whatsapp',
  String? title = 'Ayşe',
  String? content = 'Merhaba',
  int at = 0,
  String? category = 'msg',
  String? sender,
  bool read = false,
  bool summary = false,
  int? recalledAt,
  String? imagePath,
  bool own = false,
  String? earlier,
}) =>
    NotificationModel(
      id: id,
      packageName: pkg,
      title: title,
      content: content,
      timestamp: at,
      category: category,
      isGroupSummary: summary,
      messagingUser: sender,
      isRead: read,
      recalledAt: recalledAt,
      imagePath: imagePath,
      isOwn: own,
      earlierText: earlier,
    );

void main() {
  group('Conversation.group', () {
    test('puts one person\'s messages together, oldest first', () {
      final chats = Conversation.group([
        n(1, at: 300, content: 'üç'),
        n(2, at: 100, content: 'bir'),
        n(3, at: 200, content: 'iki'),
      ]);
      expect(chats, hasLength(1));
      expect(chats.single.messages.map((m) => m.content), ['bir', 'iki', 'üç']);
      expect(chats.single.latest.content, 'üç');
    });

    test('the same name in two apps is two conversations', () {
      final chats = Conversation.group([
        n(1, pkg: 'com.whatsapp'),
        n(2, pkg: 'org.telegram.messenger'),
      ]);
      expect(chats.map((c) => c.packageName), unorderedEquals(['com.whatsapp', 'org.telegram.messenger']));
    });

    test('the most recently active conversation comes first', () {
      final chats = Conversation.group([
        n(1, title: 'Ayşe', at: 100),
        n(2, title: 'Mehmet', at: 300),
        n(3, title: 'Kerem', at: 200),
      ]);
      expect(chats.map((c) => c.title), ['Mehmet', 'Kerem', 'Ayşe']);
    });

    test('an unread count in the title does not split a chat', () {
      final chats = Conversation.group([
        n(1, title: 'Aile', at: 1),
        n(2, title: 'Aile (2 mesaj)', at: 2),
        n(3, title: 'Aile (3 messages)', at: 3),
      ]);
      expect(chats.single.title, 'Aile');
      expect(chats.single.messages, hasLength(3));
    });

    test('app notifications, summaries and nameless rows stay out', () {
      final chats = Conversation.group([
        n(1, pkg: 'com.android.shell', category: null, title: 'Pil %15'),
        n(2, summary: true),
        n(3, title: null, sender: null),
        n(4, title: 'Ayşe'),
      ]);
      expect(chats.single.title, 'Ayşe');
    });

    test('a verified messaging app counts even without the message category', () {
      final chats = Conversation.group([n(1, pkg: 'com.whatsapp', category: null)]);
      expect(chats, hasLength(1));
    });

    test('a nameless message falls back to its sender', () {
      final chats = Conversation.group([n(1, title: '  ', sender: 'Kerem')]);
      expect(chats.single.title, 'Kerem');
    });
  });

  // Android titles a group chat's notification after whoever wrote last
  // ("Family: Ayşe"), so filed by title alone one group became a chat for each
  // person in it - and for each unread count.
  group('group chats', () {
    test('are one chat, whoever wrote and however many are unread', () {
      final chats = Conversation.group([
        n(1, title: 'Aile: Annem', sender: 'Annem', at: 1, content: 'Neredesiniz'),
        n(2, title: 'Aile (2 mesaj): Babam', sender: 'Babam', at: 2, content: 'Yoldayız'),
        n(3, title: 'Aile (3 messages): Annem', sender: 'Annem', at: 3, content: 'Tamam'),
        n(4, title: 'Aile', sender: 'Siz', at: 4, content: 'Geldik'),
      ]);
      expect(chats.single.title, 'Aile');
      expect(chats.single.isGroup, isTrue);
      expect(chats.single.messages.map((m) => m.id), [1, 2, 3, 4]);
    });

    test('are put together also from rows titled after somebody else', () {
      // Before 2.0.6 every message of a burst got the newest one's title.
      final chats = Conversation.group([
        n(1, title: 'Aile: Babam', sender: 'Annem', at: 1),
        n(2, title: 'Aile: Babam', sender: 'Babam', at: 2),
      ]);
      expect(chats.single.title, 'Aile');
      expect(chats.single.messages, hasLength(2));
    });

    test('name their senders even while only one person has written', () {
      final chat = Conversation.group([n(1, title: 'Aile: Annem', sender: 'Annem')]).single;
      expect(chat.title, 'Aile');
      expect(chat.isGroup, isTrue);
    });

    test('and the private chat with one of their members stay apart', () {
      final chats = Conversation.group([
        n(1, title: 'Aile: Annem', sender: 'Annem', at: 1),
        n(2, title: 'Annem', sender: 'Annem', at: 2),
      ]);
      expect(chats.map((c) => (c.title, c.isGroup)), [('Annem', false), ('Aile', true)]);
    });

    test('may have a colon in their own name', () {
      final chats = Conversation.group([
        n(1, title: 'Proje: Tasarım: Kerem', sender: 'Kerem', at: 1),
        n(2, title: 'Proje: Tasarım: Ayşe', sender: 'Ayşe', at: 2),
      ]);
      expect(chats.single.title, 'Proje: Tasarım');
    });

    test('are only read from a title that ends in somebody who writes', () {
      final chats = Conversation.group([
        n(1, title: 'Re: toplantı', sender: 'Kerem', at: 1),
        n(2, title: 'Dr: Ayşe', sender: 'Dr: Ayşe', at: 2),
      ]);
      expect(chats.map((c) => (c.title, c.isGroup)), [('Dr: Ayşe', false), ('Re: toplantı', false)]);
    });

    test('with the same name in two apps are two chats', () {
      final chats = Conversation.group([
        n(1, title: 'Aile: Annem', sender: 'Annem'),
        n(2, title: 'Aile: Annem', sender: 'Annem', pkg: 'org.telegram.messenger'),
      ]);
      expect(chats, hasLength(2));
    });
  });

  group('a number in brackets', () {
    test('is part of a name unless it counts messages', () {
      const names = ['Mezunlar (2019)', 'Mezunlar (2020)', 'Veliler (2. sınıf)', 'Veliler (3. sınıf)', 'Satış (1)', 'Satış (2)'];
      final chats = Conversation.group([
        for (final (i, name) in names.indexed) n(i, title: name, sender: 'Kerem', at: -i),
        n(9, title: 'Mezunlar (2020) (3 mesaj)', at: -9),
      ]);
      expect(chats.map((c) => c.title), names);
    });

    test('counts messages in whatever language the phone speaks', () {
      for (final count in [
        '3 messages', '2 yeni mesaj', '1 MESAJ', '3 ileti', '3 Nachrichten', '3 mensajes', '3 mensagens', //
        '2 сообщения', '3 رسائل', '٣ رسائل', '3 件のメッセージ', '3 条消息',
      ]) {
        expect(Conversation.normalizeTitle('Aile ($count)'), 'Aile', reason: count);
      }
      expect(Conversation.normalizeTitle('Kulüp (2 iletişim)'), 'Kulüp (2 iletişim)');
    });

    test('counts messages after a person\'s own name', () {
      // Telegram on Android 8 and older, kept before 2.0.6.
      expect(Conversation.normalizeTitle('Ayşe (3)', sender: 'Ayşe'), 'Ayşe');
      expect(Conversation.normalizeTitle('Ahmet (2)', sender: 'Ahmet (2)'), 'Ahmet (2)');
      expect(Conversation.normalizeTitle('Aile (2)', sender: 'Ayşe'), 'Aile (2)');
    });

    test('can end the name of somebody in a group', () {
      final chats = Conversation.group([
        n(1, title: 'Aile: Ahmet (2)', sender: 'Ahmet (2)', at: 1),
        n(2, title: 'Aile (2 mesaj): Annem', sender: 'Annem', at: 2),
      ]);
      expect(chats.single.title, 'Aile');
    });
  });

  test('a person titled twice over is still one person', () {
    for (final title in ['Ayşe: Ayşe', 'Ayşe (2 messages): Ayşe']) {
      final chat = Conversation.group([n(1, title: title, sender: 'Ayşe')]).single;
      expect((chat.title, chat.isGroup), ('Ayşe', false));
    }
  });

  group('what the owner answered from the notification', () {
    test('is part of the chat, and makes no group of it', () {
      final chat = Conversation.group([
        n(1, at: 1, title: 'Ayşe', sender: 'Ayşe', content: 'Neredesin?'),
        n(2, at: 2, title: 'Ayşe', sender: 'Siz', content: 'Yoldayım', own: true),
      ]).single;
      expect(chat.messages, hasLength(2));
      expect(chat.isGroup, isFalse);
      expect(chat.messages.map(chat.senderOf), [null, null]);
    });

    test('has no sender to name or to find in a group', () {
      final chat = Conversation.group([
        n(1, at: 1, title: 'Aile: Annem', sender: 'Annem', content: 'Neredesiniz?'),
        n(2, at: 2, title: 'Aile', sender: 'Berk', content: 'Yoldayım', own: true),
      ]).single;
      expect(chat.isGroup, isTrue);
      expect(chat.messages.map(chat.senderOf), ['Annem', null]);
      expect(chat.latestSaying('berk'), isNull);
      expect(chat.latestSaying('annem')?.id, 1);
    });

    test('never names a chat', () {
      expect(Conversation.group([n(1, title: null, sender: 'Siz', own: true)]), isEmpty);
    });
  });

  test('messages of the same second keep the order they arrived in', () {
    final chat = Conversation.group([n(3, at: 5), n(1, at: 5), n(2, at: 5)]).single;
    expect(chat.messages.map((m) => m.id), [1, 2, 3]);
  });

  group('searching a chat', () {
    Conversation chat(List<NotificationModel> messages) => Conversation.group(messages).single;

    test('goes by what was said, not by who the chat is with', () {
      final c = chat([
        n(1, at: 1, sender: 'Ayşe', content: 'Ayşe geldi mi?'),
        n(2, at: 2, sender: 'Ayşe', content: 'AYŞE!'),
        n(3, at: 3, sender: 'Ayşe', content: 'Tamam'),
      ]);
      expect(c.saying('ayse').map((m) => m.id), [1, 2]);
      expect(c.latestSaying('ayse')!.id, 2);
      expect(c.latestSaying('mehmet'), isNull);
    });

    test('also goes by what was said before an edit', () {
      final chat = Conversation.group([
        n(1, at: 1, content: 'Saat dokuzda', earlier: 'Saat yedide\u001ESaat sekizde'),
        n(2, at: 2, content: 'Olur'),
      ]).single;
      expect(chat.latestSaying('yedi')?.id, 1);
      expect(chat.latestSaying('dokuz')?.id, 1);
      expect(chat.latestSaying('onda'), isNull);
    });

    test('in a group also goes by who said it', () {
      final c = chat([
        n(1, title: 'Aile: Annem', sender: 'Annem', at: 1, content: 'Neredesiniz'),
        n(2, title: 'Aile: Babam', sender: 'Babam', at: 2, content: 'Yoldayız'),
      ]);
      expect(c.saying('annem').map((m) => m.id), [1]);
      expect(c.saying('aile'), isEmpty);
    });
  });

  group('Conversation counts', () {
    final chat = Conversation.group([
      n(1, at: 1, read: true),
      n(2, at: 2, recalledAt: 5),
      n(3, at: 3, imagePath: '/x.jpg'),
    ]).single;

    test('unread, recalled and photos', () {
      expect(chat.unreadCount, 2);
      expect(chat.recalledCount, 1);
      expect(chat.photoCount, 1);
    });

    test('a group is a chat with more than one sender', () {
      expect(chat.isGroup, isFalse);
      final group = Conversation.group([
        n(1, title: 'Aile', sender: 'Annem'),
        n(2, title: 'Aile', sender: 'Babam'),
      ]).single;
      expect(group.isGroup, isTrue);
    });
  });
}
