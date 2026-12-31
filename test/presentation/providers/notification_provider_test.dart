import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/presentation/providers/notification_provider.dart';

/// Covers the archive filtering rules, with an emphasis on the Recall Radar
/// filter added with new feature A. The native side is faked so these run on a
/// plain `flutter test` with no device attached.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.example.notification_keeper/notifications');
  late List<String> calledMethods;
  late List<Map<Object?, Object?>> readCalls;

  Map<String, Object?> row({
    required int id,
    String packageName = 'com.whatsapp',
    String? title,
    String? content,
    int timestamp = 1700000000000,
    bool isStarred = false,
    bool isRead = true,
    String? tags,
    int? recalledAt,
    bool codeShredded = false,
    String? imagePath,
  }) {
    return {
      'id': id,
      'packageName': packageName,
      'title': title ?? 'Title $id',
      'content': content ?? 'Body $id',
      'subText': null,
      'timestamp': timestamp,
      'category': 'msg',
      'groupKey': null,
      'isGroupSummary': false,
      'messagingUser': null,
      'isRead': isRead,
      'isStarred': isStarred,
      'tags': tags,
      'isOtp': false,
      'extractedCode': null,
      'isPriorityFlagged': false,
      'imagePath': imagePath,
      'recalledAt': recalledAt,
      'codeShredded': codeShredded,
    };
  }

  late List<Map<String, Object?>> stored;

  setUp(() {
    calledMethods = [];
    readCalls = [];
    // Distinct timestamps so the "newest first" ordering the provider applies
    // is unambiguous and these expectations don't depend on sort stability.
    stored = [
      row(id: 1, title: 'Plain', timestamp: 1700000001000),
      row(id: 2, title: 'Withdrawn', timestamp: 1700000002000, recalledAt: 1700000005000),
      row(id: 3, title: 'Starred', timestamp: 1700000003000, isStarred: true),
      row(id: 4, title: 'Also withdrawn', timestamp: 1700000004000, recalledAt: 1700000009000),
      row(id: 5, title: 'Unread', timestamp: 1700000005000, isRead: false),
    ];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      calledMethods.add(call.method);
      switch (call.method) {
        case 'shredExpiredCodesNow':
          return 0;
        case 'getAllNotifications':
          return stored;
        case 'deleteNotification':
          return true;
        case 'toggleStar':
          return true;
        case 'setRead':
          readCalls.add(call.arguments as Map<Object?, Object?>);
          return true;
        default:
          throw MissingPluginException('Unmocked method: ${call.method}');
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('Recall Radar filter (new feature A)', () {
    test('the default "all" mode shows withdrawn notifications alongside the rest',
        () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      expect(provider.notifications.length, 5);
    });

    test('the "recalled" mode keeps only notifications their sender took back',
        () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      provider.setFilterMode('recalled');

      expect(provider.notifications.map((n) => n.id), [4, 2]);
      expect(provider.notifications.every((n) => n.isRecalled), true);
    });

    test('switching back to "all" restores the full list', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      provider.setFilterMode('recalled');
      provider.setFilterMode('all');

      expect(provider.notifications.length, 5);
    });

    test('the recalled filter composes with the text search', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      provider.setFilterMode('recalled');
      provider.search('also');

      expect(provider.notifications.map((n) => n.id), [4]);
    });

    test('yields an empty list rather than everything when nothing was recalled',
        () async {
      stored = [row(id: 1), row(id: 2)];
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      provider.setFilterMode('recalled');

      expect(provider.notifications, isEmpty);
    });
  });

  group('Photo vault filter', () {
    test('the "photos" mode keeps only notifications that carried a picture', () async {
      stored = [
        row(id: 1, timestamp: 1700000001000),
        row(id: 2, timestamp: 1700000002000, imagePath: '/data/photos/a.jpg'),
        row(id: 3, timestamp: 1700000003000, imagePath: '/data/photos/b.jpg', recalledAt: 1700000009000),
      ];
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      provider.setFilterMode('photos');

      expect(provider.notifications.map((n) => n.id), [3, 2]);
    });

    test('a photo the sender deleted is still listed, with its recall flag', () async {
      stored = [row(id: 9, imagePath: '/data/photos/c.jpg', recalledAt: 1700000009000)];
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      provider.setFilterMode('photos');

      final kept = provider.notifications.single;
      expect(kept.hasImage, true);
      expect(kept.isRecalled, true);
    });
  });

  group('Code Shredder hook (new feature B)', () {
    test('a refresh runs the shred pass before reading the archive, so an '
        'expired code can never be drawn even once', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      expect(calledMethods, contains('shredExpiredCodesNow'));
      expect(
        calledMethods.indexOf('shredExpiredCodesNow'),
        lessThan(calledMethods.indexOf('getAllNotifications')),
      );
    });

    test('a failing shred pass must not stop the archive from loading', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'shredExpiredCodesNow') {
          throw MissingPluginException('native side unavailable');
        }
        if (call.method == 'getAllNotifications') return stored;
        return null;
      });

      final provider = NotificationProvider();
      await provider.fetchNotifications();

      expect(provider.notifications.length, 5);
    });
  });

  group('Real undo', () {
    // The old Undo re-fetched after the row was already gone natively, so it
    // could never bring anything back.
    int deleteCalls() => calledMethods.where((m) => m == 'deleteNotification').length;

    test('a delete leaves the list at once but not the database', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      provider.deleteWithUndo(3);

      expect(provider.notifications.map((n) => n.id), isNot(contains(3)));
      expect(provider.isPendingDelete(3), isTrue);
      expect(deleteCalls(), 0);
      provider.dispose();
    });

    test('undo puts it back where it was, and nothing reaches the database', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      final before = provider.notifications.map((n) => n.id).toList();

      provider.deleteWithUndo(3);
      final restored = provider.undoDelete(3);

      expect(restored, isTrue);
      expect(provider.notifications.map((n) => n.id).toList(), before);
      expect(deleteCalls(), 0);
      provider.dispose();
    });

    test('undo after the window has closed reports false', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      provider.deleteWithUndo(3);
      await provider.flushPendingDeletes();

      expect(provider.undoDelete(3), isFalse);
      provider.dispose();
    });

    test('going to the background commits pending deletes immediately', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      provider.deleteWithUndo(2);
      provider.deleteWithUndo(4);

      await provider.flushPendingDeletes();

      expect(deleteCalls(), 2);
      expect(provider.isPendingDelete(2), isFalse);
      provider.dispose();
    });

    testWidgets('the delete reaches the database once the undo window closes', (tester) async {
      final provider = NotificationProvider();
      await tester.runAsync(() => provider.fetchNotifications());
      provider.deleteWithUndo(1);

      await tester.pump(NotificationProvider.undoWindow - const Duration(milliseconds: 100));
      expect(deleteCalls(), 0);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      expect(deleteCalls(), 1);
      provider.dispose();
    });

    test('a reload during the window does not bring the deleted row back', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      provider.deleteWithUndo(5);

      await provider.fetchNotifications(silent: true);

      expect(provider.notifications.map((n) => n.id), isNot(contains(5)));
      provider.dispose();
    });
  });

  group('Live refresh', () {
    test('a silent reload never flips the loading state', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      final states = <bool>[];
      provider.addListener(() => states.add(provider.isLoading));

      await provider.fetchNotifications(silent: true);

      expect(states, isNot(contains(true)));
      provider.dispose();
    });

    test('an older reload that finishes last does not hide what just arrived', () async {
      // The first read is slow and sees the archive before the new message;
      // the second, started by the live update, sees it and finishes first.
      final slowRead = Completer<List<Map<String, Object?>>>();
      final before = List.of(stored);
      final after = [...stored, row(id: 6, title: 'Just arrived', timestamp: 1700000006000)];
      var reads = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'shredExpiredCodesNow') return 0;
        if (call.method == 'getAllNotifications') return ++reads == 1 ? slowRead.future : after;
        throw MissingPluginException('Unmocked method: ${call.method}');
      });
      final provider = NotificationProvider();

      final older = provider.fetchNotifications();
      await provider.fetchNotifications(silent: true);
      expect(provider.notifications.map((n) => n.title), contains('Just arrived'));

      slowRead.complete(before);
      await older;

      expect(provider.notifications.map((n) => n.title), contains('Just arrived'));
      expect(provider.isLoading, false);
      provider.dispose();
    });
  });

  group('App chips', () {
    test('the busiest apps come first, ties alphabetically - not the alphabetically first ones', () async {
      stored = [
        row(id: 1, packageName: 'com.a.quiet'),
        row(id: 2, packageName: 'com.whatsapp'),
        row(id: 3, packageName: 'com.whatsapp'),
        row(id: 4, packageName: 'com.whatsapp'),
        row(id: 5, packageName: 'com.c.middle'),
        row(id: 6, packageName: 'com.c.middle'),
        row(id: 7, packageName: 'com.b.busy'),
        row(id: 8, packageName: 'com.b.busy'),
        row(id: 9, packageName: 'com.b.busy'),
      ];
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      expect(provider.appsByActivity, ['com.b.busy', 'com.whatsapp', 'com.c.middle', 'com.a.quiet']);
      provider.dispose();
    });
  });

  group('Read and unread', () {
    test('a whole chat is marked in one call, and only what changes', () async {
      stored = [row(id: 1, isRead: false), row(id: 2), row(id: 3, isRead: false), row(id: 4, isRead: false)];
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      var updates = 0;
      provider.addListener(() => updates++);

      await provider.setRead([1, 2, 3], true);

      expect(readCalls.single['ids'], unorderedEquals([1, 3]));
      expect(readCalls.single['isRead'], true);
      expect(updates, 1);
      expect(provider.allNotifications.where((n) => !n.isRead).map((n) => n.id), [4]);
      provider.dispose();
    });

    test('nothing to change is nothing to save', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();

      await provider.setRead([1, 2], true);

      expect(readCalls, isEmpty);
      provider.dispose();
    });
  });

  group('Search', () {
    test('finds words however their Turkish letters were typed', () async {
      stored = [
        row(id: 1, title: 'Banka', content: 'ŞİFRENİZ: 482913', timestamp: 1700000003000),
        row(id: 2, title: 'Ayşe', content: 'Işığı kapat', timestamp: 1700000002000),
        row(id: 3, title: 'Kargo', content: 'Yola çıktı', tags: 'Alışveriş', timestamp: 1700000001000),
      ];
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      List<int> found(String query) {
        provider.search(query);
        return provider.notifications.map((n) => n.id).toList();
      }

      expect(found('sifre'), [1]);
      expect(found('şifre'), [1]);
      expect(found('IŞIĞI'), [2]);
      expect(found('isigi'), [2]);
      expect(found('alisveris'), [3]);
      expect(found('com.whatsapp'), [1, 2, 3]);
      expect(found('  '), [1, 2, 3]);
      provider.dispose();
    });
  });

  group('Chats', () {
    test('are worked out once, and again only when the archive changed', () async {
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      final chats = provider.conversations;
      expect(chats, hasLength(5));

      provider.search('withdrawn');
      provider.setFilterMode('starred');
      expect(identical(provider.conversations, chats), isTrue);

      provider.deleteWithUndo(3);
      expect(provider.conversations, hasLength(4));
      provider.undoDelete(3);
      expect(provider.conversations, hasLength(5));

      await provider.toggleStar(1);
      expect(identical(provider.conversations, chats), isFalse);
      provider.dispose();
    });

    test('stay as they were arranged when the app starts again', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = NotificationProvider();
      await provider.fetchNotifications();
      final [a, b, c, ...] = provider.conversations;
      await provider.arrangeChats(provider.book.merged(a.key, b.key).named(a.key, 'Ablam').withPinned(c.key, true));
      expect(provider.conversations.map((chat) => chat.name).take(2), [c.name, 'Ablam']);
      expect(provider.chatCalled(b.packageName, b.title)!.name, 'Ablam', reason: 'it is part of that one now');
      provider.dispose();

      final again = NotificationProvider();
      await again.loadBook();
      await again.fetchNotifications();
      expect(again.conversations.map((chat) => chat.name).take(2), [c.name, 'Ablam']);
      again.dispose();
    });

    test('show in their usual order when that cannot be read', () async {
      SharedPreferences.setMockInitialValues({'chatBook': '{"names": '});
      final provider = NotificationProvider();
      await provider.loadBook();
      await provider.fetchNotifications();
      expect(provider.conversations, hasLength(5));
      provider.dispose();
    });
  });
}
