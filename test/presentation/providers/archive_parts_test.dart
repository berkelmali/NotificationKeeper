import 'dart:async';

import 'package:app/presentation/providers/notification_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A large archive is read in parts: the newest are on the screen at once, the
/// others follow, and nothing that happens meanwhile is lost.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Map<int, Map<String, Object?>> stored;
  late List<String> calls;
  late NotificationProvider archive;

  /// Reads of older parts wait for this one.
  Completer<void>? hold;
  List<int>? changes;
  int? brokenAfter;

  void put(int id, {String app = 'com.whatsapp', int? at, bool read = false}) => stored[id] = {
        'id': id,
        'packageName': app,
        'title': 'Ayşe',
        'content': 'Mesaj $id',
        // Not in the order of the ids: what an old phone sends comes late.
        'timestamp': at ?? 1700000000000 + (id % 10 == 0 ? id - 5 : id) * 1000,
        'isRead': read,
      };

  List<int> ids() => [for (final n in archive.allNotifications) n.id];
  List<int> newestFirst() => (stored.values.toList()
        ..sort((a, b) {
          final byTime = (b['timestamp']! as int).compareTo(a['timestamp']! as int);
          return byTime != 0 ? byTime : (b['id']! as int).compareTo(a['id']! as int);
        }))
      .map((row) => row['id']! as int)
      .toList();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    stored = {};
    calls = [];
    hold = null;
    changes = null;
    brokenAfter = null;
    for (var id = 1; id <= 2500; id++) {
      put(id);
    }
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'shredExpiredCodesNow':
          return 0;
        case 'getAllNotifications':
          final arguments = call.arguments as Map;
          if (arguments['newest'] case final int newest) {
            calls.add('newest');
            return [for (final id in newestFirst().take(newest)) stored[id]];
          }
          final after = arguments['after'] as int;
          calls.add('after $after');
          if (after == brokenAfter) throw PlatformException(code: 'DB_ERROR');
          final rows = (stored.keys.where((id) => id > after).toList()..sort()).take(arguments['limit'] as int);
          final page = [for (final id in rows) stored[id]];
          await hold?.future;
          return page;
        case 'getNotifications':
          final wanted = (call.arguments['ids'] as List).cast<int>().toList()..sort();
          calls.add('$wanted');
          return [for (final id in wanted) ?stored[id]];
        case 'archiveChanges':
          calls.add('changes');
          return changes;
        case 'setRead':
          for (final id in (call.arguments['ids'] as List).cast<int>()) {
            put(id, read: call.arguments['isRead'] as bool);
          }
          return true;
      }
      return null;
    });
    archive = NotificationProvider();
    addTearDown(() => archive.dispose());
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  /// Opens the archive, and stops while its older parts are on their way.
  Future<(Completer<void>, Future<bool>)> open() async {
    final gate = hold = Completer<void>();
    final loading = archive.fetchNotifications();
    await pumpEventQueue();
    return (gate, loading);
  }

  test('the newest are there at once, then everything, in order', () async {
    final (gate, loading) = await open();
    expect(ids(), newestFirst().take(200));
    expect(archive.isLoading, isFalse);
    expect(archive.isReadingRest, isTrue);
    var drawn = 0;
    archive.addListener(() => drawn++);
    gate.complete();
    await loading;
    expect(ids(), newestFirst());
    expect(archive.isReadingRest, isFalse);
    expect(calls, ['newest', 'after 0', 'after 1000', 'after 2000']);
    expect(drawn, 1, reason: 'the list does not jump with every part');
  });

  test('a small archive is read once', () async {
    stored.removeWhere((id, _) => id > 199);
    await archive.fetchNotifications();
    expect(ids(), newestFirst());
    expect(calls, ['newest']);
  });

  test('one that ends exactly with a part is whole as well', () async {
    for (final count in [2000, 200]) {
      stored.removeWhere((id, _) => id > count);
      await archive.fetchNotifications();
      expect(ids(), newestFirst());
    }
  });

  test('what comes, goes and changes meanwhile is right in the end', () async {
    final (gate, loading) = await open();
    put(2501);
    stored.remove(3);
    put(4, at: 1800000000000);
    archive.changed({2501, 3, 4});
    await archive.catchUp();
    await archive.markAsRead(2499);
    gate.complete();
    await loading;
    expect(ids(), newestFirst());
    expect(ids().first, 4);
    expect(archive.allNotifications.firstWhere((n) => n.id == 2499).isRead, isTrue);
    expect(calls.last, '[3, 4, 2499, 2501]');
  });

  test('a change nobody could name meanwhile is asked for at the end', () async {
    final (gate, loading) = await open();
    stored.remove(1);
    changes = [1];
    archive.changed(null);
    gate.complete();
    await loading;
    expect(ids(), newestFirst());
    expect(calls.sublist(calls.length - 2), ['changes', '[1]']);
  });

  test('a deletion that can still be undone stays undone or done', () async {
    final (gate, loading) = await open();
    archive.deleteWithUndo(2498);
    gate.complete();
    await loading;
    expect(ids(), isNot(contains(2498)));
    archive.undoDelete(2498);
    expect(ids(), newestFirst());
    await archive.catchUp();
    expect(ids(), newestFirst());
  });

  test('coming back reads only what changed', () async {
    await archive.fetchNotifications();
    calls.clear();
    archive.changed(null);
    changes = [];
    await archive.catchUp();
    expect(calls, ['changes']);

    calls.clear();
    put(2501);
    changes = [2501];
    archive.changed(null);
    await archive.catchUp();
    expect(calls, ['changes', '[2501]']);
    expect(ids(), newestFirst());
  });

  test('coming back draws the screen again though nothing changed, for "just now" is no longer that', () async {
    await archive.fetchNotifications();
    calls.clear();
    changes = [];
    var drawn = 0;
    archive.addListener(() => drawn++);
    archive.changed(null);
    await archive.catchUp();
    expect(calls, ['changes']);
    expect(drawn, 1);
  });

  test('and everything when that is not known, or is too much', () async {
    await archive.fetchNotifications();
    for (final answer in [null, List.generate(2001, (i) => i)]) {
      calls.clear();
      changes = answer;
      archive.changed(null);
      await archive.catchUp();
      expect(calls, ['changes', 'newest', 'after 0', 'after 1000', 'after 2000']);
    }
  });

  test('a part that cannot be read is not the end: the next time starts over', () async {
    brokenAfter = 1000;
    await archive.fetchNotifications();
    expect(ids(), newestFirst().take(200));
    expect(archive.isReadingRest, isFalse);
    brokenAfter = null;
    await archive.catchUp();
    expect(ids(), newestFirst());

    // Once it was whole, a failure takes nothing away.
    brokenAfter = 1000;
    await archive.fetchNotifications(silent: true);
    expect(ids(), newestFirst());
  });

  test('an archive whose newest are all hidden does not look empty', () async {
    for (final id in newestFirst().take(200)) {
      put(id, app: 'com.secret');
    }
    await archive.setHiddenApps({'com.secret'});
    final (gate, loading) = await open();
    expect(archive.isLoading, isTrue);
    gate.complete();
    await loading;
    expect(archive.allNotifications, hasLength(2300));
  });
}
