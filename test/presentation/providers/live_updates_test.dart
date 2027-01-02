import 'dart:async';

import 'package:app/data/services/notification_events.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a notification costs that arrives while the app is open: the row it is
/// about, however large the archive is.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// The archive of the native side, by id.
  late Map<int, Map<String, Object?>> stored;
  late List<String> calls;
  late NotificationProvider archive;

  /// Reads wait for this one, if it is set, after they have seen the archive.
  Completer<void>? hold;

  /// So do writes, before they change it.
  Completer<void>? holdWrite;
  var shredded = 0;
  var broken = false;

  void put(int id, {String? text, int? at, String app = 'com.whatsapp', String? image, bool read = false, bool starred = false}) => stored[id] = {
        'id': id,
        'packageName': app,
        'title': 'Ayşe',
        'content': text ?? 'Mesaj $id',
        'timestamp': at ?? 1700000000000 + id * 1000,
        'category': 'msg',
        'isGroupSummary': false,
        'isRead': read,
        'isStarred': starred,
        'imagePath': image,
      };

  List<int> ids() => [for (final n in archive.allNotifications) n.id];
  String? textOf(int id) => archive.allNotifications.firstWhere((n) => n.id == id).content;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    stored = {};
    calls = [];
    hold = null;
    holdWrite = null;
    shredded = 0;
    broken = false;
    for (var id = 1; id <= 5; id++) {
      put(id);
    }
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'shredExpiredCodesNow':
          return shredded;
        case 'getAllNotifications':
          calls.add('all');
          final rows = stored.values.toList()..sort((a, b) => (b['timestamp']! as int).compareTo(a['timestamp']! as int));
          await hold?.future;
          return rows;
        case 'getNotifications':
          final wanted = (call.arguments['ids'] as List).cast<int>();
          calls.add('${wanted.toList()..sort()}');
          if (broken) throw PlatformException(code: 'DB_ERROR');
          final rows = [for (final id in wanted) ?stored[id]];
          await hold?.future;
          return rows;
        case 'deleteNotification':
          await holdWrite?.future;
          stored.remove(call.arguments['id']);
          return true;
        case 'toggleStar':
          await holdWrite?.future;
          put(call.arguments['id'] as int, starred: call.arguments['isStarred'] as bool);
          return true;
        case 'setRead':
          await holdWrite?.future;
          for (final id in (call.arguments['ids'] as List).cast<int>()) {
            put(id, read: call.arguments['isRead'] as bool);
          }
          return true;
      }
      return null;
    });
    archive = NotificationProvider();
    await archive.fetchNotifications();
    calls.clear();
  });

  tearDown(() {
    archive.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> change(Set<int>? rows) {
    archive.changed(rows);
    return archive.catchUp();
  }

  test('a new message is read alone, and is the newest', () async {
    put(6);
    await change({6});
    expect(calls, ['[6]']);
    expect(ids(), [6, 5, 4, 3, 2, 1]);
    expect(archive.notifications.first.id, 6);
    expect(archive.conversations.single.latest.id, 6);
  });

  test('a message that was sent earlier takes its place in time', () async {
    put(6, at: 1700000002500);
    put(7, at: 1699999999999);
    await change({6, 7});
    expect(ids(), [5, 4, 3, 6, 2, 1, 7]);
  });

  test('what changed about a message is seen: its photo, its text, its time', () async {
    put(3, image: '/photo.jpg');
    put(2, text: 'Düzeltildi', at: 1700000009000);
    await change({2, 3});
    expect(ids(), [2, 5, 4, 3, 1]);
    expect(textOf(2), 'Düzeltildi');
    expect(archive.allNotifications.firstWhere((n) => n.id == 3).hasImage, true);
  });

  test('a row that is not there any more leaves the list', () async {
    stored.remove(4);
    await change({4});
    expect(ids(), [5, 3, 2, 1]);
  });

  test('a burst is one read, and a change nobody can name reads everything', () async {
    put(6);
    put(7);
    archive.changed({6});
    archive.changed({7});
    await archive.catchUp();
    expect(calls, ['[6, 7]']);

    calls.clear();
    put(8);
    archive.changed({8});
    archive.changed(null);
    await archive.catchUp();
    expect(calls, ['all']);
    expect(ids().first, 8);

    calls.clear();
    await archive.catchUp();
    expect(calls, isEmpty, reason: 'nothing changed since');
  });

  test('before the archive was ever read, one row is not the archive', () async {
    final fresh = NotificationProvider();
    addTearDown(fresh.dispose);
    put(6);
    fresh.changed({6});
    await fresh.catchUp();
    expect(calls, ['all']);
    expect(fresh.allNotifications, hasLength(6));
  });

  test('a code whose time was up goes at once, wherever it is in the list', () async {
    put(1, text: 'Kodunuz ••••••');
    put(6);
    shredded = 1;
    await change({6});
    expect(calls, ['all']);
    expect(textOf(1), 'Kodunuz ••••••');
  });

  test('deleted or hidden rows do not come back with a change', () async {
    archive.deleteWithUndo(5);
    await archive.setHiddenApps({'com.secret'});
    calls.clear();
    put(5, image: '/late.jpg');
    put(6, app: 'com.secret');
    await change({5, 6});
    expect(calls, ['[5, 6]']);
    expect(ids(), [4, 3, 2, 1]);

    // Undone, it is as it is now: with the photo that came meanwhile.
    archive.undoDelete(5);
    await archive.catchUp();
    expect(ids(), [5, 4, 3, 2, 1]);
    expect(archive.allNotifications.first.hasImage, true);
    await archive.flushPendingDeletes();
  });

  test('a change while the whole archive is being read is not lost', () async {
    final gate = hold = Completer<void>();
    final whole = archive.fetchNotifications(silent: true);
    await pumpEventQueue();
    hold = null;
    put(6);
    await change({6});
    gate.complete();
    await whole;
    expect(ids(), [6, 5, 4, 3, 2, 1]);
  });

  test('of two changes that overlap neither is lost, nor undone by the older one', () async {
    final gate = hold = Completer<void>();
    put(6, text: 'ilk hali');
    put(7);
    final first = change({6, 7});
    await pumpEventQueue();
    hold = null;
    put(6, text: 'son hali');
    await change({6});
    gate.complete();
    await first;
    expect(ids(), [7, 6, 5, 4, 3, 2, 1]);
    expect(textOf(6), 'son hali');
  });

  test('a row that changes again while it is read is read again', () async {
    final gate = hold = Completer<void>();
    put(6, text: 'ilk hali');
    final first = change({6});
    await pumpEventQueue();
    put(6, text: 'son hali');
    archive.changed({6});
    gate.complete();
    await first;
    await archive.catchUp();
    expect(textOf(6), 'son hali');
  });

  test('nor is a change lost that comes during a reload and cannot be named', () async {
    final gate = hold = Completer<void>();
    final whole = archive.fetchNotifications(silent: true);
    await pumpEventQueue();
    stored.remove(1);
    archive.changed(null);
    gate.complete();
    await whole;
    await archive.catchUp();
    expect(ids(), [5, 4, 3, 2]);
  });

  test('an archive that seemed empty is read whole', () async {
    final rows = Map.of(stored);
    stored.clear();
    await archive.fetchNotifications(silent: true);
    stored.addAll(rows);
    put(6);
    await change({6});
    expect(ids(), [6, 5, 4, 3, 2, 1]);
  });

  test('when a row cannot be read, everything is', () async {
    put(6);
    broken = true;
    await change({6});
    expect(calls, ['[6]', 'all']);
    expect(ids().first, 6);
  });

  // What the user does meanwhile. The next event used to put it right, when it
  // read everything; now nothing would until the app is opened again.

  NotificationModel shown(int id) => archive.allNotifications.firstWhere((n) => n.id == id);

  test('a star given while the row is being read stays', () async {
    final gate = hold = Completer<void>();
    final reading = change({3});
    await pumpEventQueue();
    await archive.toggleStar(3);
    gate.complete();
    await reading;
    expect(shown(3).isStarred, true);
  });

  test('and one that is still being written when the row is read', () async {
    final gate = holdWrite = Completer<void>();
    final writing = archive.toggleStar(3);
    final reading = change({3});
    await pumpEventQueue();
    gate.complete();
    await Future.wait([writing, reading]);
    expect(shown(3).isStarred, true);
  });

  test('a message read while the whole archive is being read stays read', () async {
    final gate = hold = Completer<void>();
    final whole = archive.fetchNotifications(silent: true);
    await pumpEventQueue();
    await archive.markAsRead(5);
    gate.complete();
    await whole;
    expect(shown(5).isRead, true);
  });

  test('nor does it matter to a newer read that an older one starts over', () async {
    final older = hold = Completer<void>();
    final whole = archive.fetchNotifications(silent: true);
    await pumpEventQueue();
    final newer = hold = Completer<void>();
    final again = archive.fetchNotifications(silent: true);
    await pumpEventQueue();
    await archive.markAsRead(5);
    hold = null;
    older.complete();
    await pumpEventQueue();
    newer.complete();
    await Future.wait([whole, again]);
    expect(shown(5).isRead, true);
  });

  test('a row does not come back while its deletion is on its way', () async {
    final gate = holdWrite = Completer<void>();
    archive.deleteWithUndo(5);
    final deleting = archive.flushPendingDeletes();
    final reading = change({5});
    await pumpEventQueue();
    gate.complete();
    await Future.wait([deleting, reading]);
    expect(ids(), [4, 3, 2, 1]);
  });

  test('a deletion undone after something newer came goes back to its place', () async {
    archive.deleteWithUndo(5);
    put(6);
    await change({6});
    archive.undoDelete(5);
    expect(ids(), [6, 5, 4, 3, 2, 1]);
    await archive.catchUp();
    expect(ids(), [6, 5, 4, 3, 2, 1]);
  });

  test('an event names its rows, or none', () {
    expect(ArchiveEvent.of({'event': 'posted', 'ids': [3, 4]}).rows, {3, 4});
    expect(ArchiveEvent.of({'event': 'updated', 'ids': null}).rows, null);
    expect(ArchiveEvent.of({'event': 'listener', 'ids': null}).isListener, true);
  });
}
