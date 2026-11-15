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
