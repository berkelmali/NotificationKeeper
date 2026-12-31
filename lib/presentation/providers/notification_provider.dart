import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/models/chat_book.dart';
import '../../domain/models/conversation.dart';
import '../../domain/apps/known_apps.dart';
import '../../domain/cards/parcels.dart';
import '../../domain/cards/spending.dart';
import '../../domain/models/notification_model.dart';
import '../../domain/text/search_query.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationRepository _repository = NotificationRepository();
  List<NotificationModel> _allNotifications = [];
  List<NotificationModel> _filteredNotifications = [];
  bool _isLoading = false;
  String _searchQuery = '';
  String? _selectedApp;
  String _filterMode = 'all'; // all, starred, unread, tagged, recalled, photos, remote
  String? _selectedTag;

  // New feature: date-range filtering (complements text search)
  DateTimeRange? _dateRange;

  /// How long a deleted notification can still be brought back with Undo.
  static const Duration undoWindow = Duration(seconds: 5);

  // Real undo. The snackbar's "Undo" used to call fetchNotifications() after
  // the row had already been deleted natively, so it could never restore
  // anything. Deletes now wait out the undo window before they reach the
  // database, and Undo simply cancels them.
  final Map<int, _PendingDelete> _pendingDeletes = {};

  List<NotificationModel> get notifications => _filteredNotifications;
  List<NotificationModel> get allNotifications => _allNotifications;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String? get selectedApp => _selectedApp;
  String get filterMode => _filterMode;
  String? get selectedTag => _selectedTag;
  DateTimeRange? get dateRange => _dateRange;

  void setDateRange(DateTimeRange? range) {
    _dateRange = range;
    _applyFilters();
    notifyListeners();
  }

  // Worked out from the whole archive the first time a screen asks, and again
  // only once the archive changed - not on every build, nor on every letter
  // typed into a search.
  List<Conversation>? _conversations;
  Map<String, int>? _countByApp;
  List<String>? _appsByActivity;
  List<String>? _allTags;

  /// The archive's messages gathered chat by chat, arranged as the user has
  /// them.
  List<Conversation> get conversations => _conversations ??= Conversation.group(_allNotifications, book);

  static const _bookKey = 'chatBook';
  ChatBook _book = const ChatBook();

  /// The user's names for chats, and which are merged, pinned or hidden.
  ChatBook get book => _book;

  /// Reads [book]. Before the first list is drawn, or its chats would jump into
  /// place.
  Future<void> loadBook() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      _setBook(ChatBook.fromJson(jsonDecode(prefs.getString(_bookKey) ?? '{}')));
    } on FormatException catch (e) {
      debugPrint('Chat book not read: $e');
    }
  }

  Future<void> arrangeChats(ChatBook book) async {
    _setBook(book);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bookKey, jsonEncode(book.toJson()));
  }

  void _setBook(ChatBook book) {
    _book = book;
    _conversations = null;
    notifyListeners();
  }

  // --- Apps behind the vault's PIN ---

  Set<String> _hiddenApps = const {};
  bool _hiddenShown = false;

  /// The apps nothing here shows, until [showHidden].
  Set<String> get hiddenApps => _hiddenApps;

  /// The PIN was entered for them: for now they are shown like any other.
  bool get hiddenShown => _hiddenShown;

  bool isHidden(String packageName) => !_hiddenShown && _hiddenApps.contains(packageName);

  /// Before the first list is read, or it would show them for a moment.
  Future<void> loadHiddenApps() async => _hiddenApps = await const ToolsRepository().hiddenApps();

  Future<bool> setHiddenApps(Set<String> apps) async {
    _hiddenApps = apps;
    if (apps.isEmpty) _hiddenShown = false;
    _dropHidden();
    final done = await const ToolsRepository().setHiddenApps(apps);
    await fetchNotifications(silent: true);
    return done;
  }

  /// Hides [apps] as well as those already hidden.
  Future<bool> hideAlso(Set<String> apps) async =>
      _hiddenApps.containsAll(apps) || await setHiddenApps({..._hiddenApps, ...apps});

  Future<void> showHidden(bool show) async {
    if (_hiddenShown == show) return;
    _hiddenShown = show;
    // Out of sight at once; into sight once they are read.
    _dropHidden();
    if (show) await fetchNotifications(silent: true);
  }

  void _dropHidden() {
    _allNotifications = _allNotifications.where((n) => !isHidden(n.packageName)).toList();
    if (_selectedApp case final app? when isHidden(app)) _selectedApp = null;
    _archiveChanged();
    notifyListeners();
  }

  // --- Read out of the notifications (see ParcelsCard, SpendingCard) ---

  List<Parcel>? _parcels;
  List<Payment>? _payments;
  List<Parcel> get parcels => _parcels ??= parcelsIn(_allNotifications, DateTime.now());
  List<Payment> get payments => _payments ??= paymentsIn(_allNotifications);

  /// The chat that is called [title] in the app [packageName], or that it was
  /// merged into.
  Conversation? chatCalled(String packageName, String title) {
    final key = book.chatOf(Conversation.keyFor(packageName, title));
    return conversations.where((c) => c.key == key).firstOrNull;
  }

  /// The chat that has the message with this [id], or null when it is not one.
  Conversation? chatWith(int id) => conversations.where((c) => c.messages.any((m) => m.id == id)).firstOrNull;

  /// Get unique app names from notifications
  List<String> get uniqueApps {
    final apps = _allNotifications.map((n) => n.packageName).toSet().toList();
    apps.sort();
    return apps;
  }

  /// Apps by how many notifications they have in the archive, busiest first
  /// (ties alphabetically), for the few app chips there is room for. These
  /// used to be the alphabetically first ones.
  List<String> get appsByActivity => _appsByActivity ??= _busiestFirst();

  /// How many notifications of each app the archive holds.
  Map<String, int> get countByApp => _countByApp ??= _countApps();

  Map<String, int> _countApps() {
    final counts = <String, int>{};
    for (final n in _allNotifications) {
      counts[n.packageName] = (counts[n.packageName] ?? 0) + 1;
    }
    return counts;
  }

  List<String> _busiestFirst() {
    final counts = countByApp;
    return counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
  }

  /// Feature 3: Get all unique tags across all notifications
  List<String> get allTags => _allTags ??= _collectTags();

  List<String> _collectTags() {
    final tags = <String>{};
    for (var n in _allNotifications) {
      tags.addAll(n.tagList);
    }
    final sorted = tags.toList()..sort();
    return sorted;
  }

  /// Bumped by every reload. Reloads overlap - a live update arrives while the
  /// previous one is still reading - and can finish in any order; only the
  /// newest may replace the list, or an older snapshot finishing last would
  /// hide what just arrived until the next refresh.
  int _fetchGeneration = 0;

  /// Reloads the archive. [silent] skips the loading state, for background
  /// refreshes (live updates, returning to the app) where flashing the
  /// skeleton over a list the user is reading would be worse than a short wait.
  /// False when a newer reload overtook this one, and has yet to fill the list.
  Future<bool> fetchNotifications({bool silent = false}) async {
    final generation = ++_fetchGeneration;
    // It sees every change there was up to now, and until it is through nothing
    // less will do.
    _allChanged = _askWhatChanged = false;
    _readingAll = true;
    _changedRows.clear();
    _readingRows = const {};
    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }
    try {
      // New feature B: shred anything that expired since the last worker tick
      // *before* reading, so an out-of-date code is never drawn on screen even
      // for a frame. Cheap no-op while the shredder is off, and never allowed
      // to take the archive down with it if the platform call fails.
      try {
        await _repository.shredExpiredCodesNow();
      } catch (e) {
        debugPrint("Shred pass skipped: $e");
      }
      final rows = await _readArchive(generation);
      if (rows == null) return false; // a newer reload is under way
      _allNotifications = _visible(rows);
      _archiveChanged();
    } catch (e) {
      debugPrint("Error fetching notifications: $e");
      _allChanged = true;
    } finally {
      if (generation == _fetchGeneration) {
        _readingAll = _readingRest = false;
        _isLoading = false;
        notifyListeners();
      }
    }
    if (generation != _fetchGeneration) return false;
    // What came up meanwhile and could not be read along.
    if (!_allChanged && (_askWhatChanged || _changedRows.isNotEmpty)) await catchUp();
    return true;
  }

  /// So many are shown while the rest is still being read, and as many are read
  /// at a time: a large archive in one piece held up the screen for seconds.
  static const firstRows = 200;
  static const pageRows = 1000;

  bool _readingRest = false;

  /// The newest are on the screen and the others still to come: until then
  /// chats, counts and what a search finds are not complete.
  bool get isReadingRest => _readingRest;

  /// Rows the user just deleted stay hidden while their undo window runs.
  List<NotificationModel> _visible(Iterable<NotificationModel> rows) =>
      rows.where((n) => !_pendingDeletes.containsKey(n.id) && !isHidden(n.packageName)).toList();

  /// The whole archive, newest first, read piece by piece. What changed in a
  /// piece since it was read, by the user or by a live update, is read again at
  /// the end. Null when a newer reload overtook this one.
  Future<List<NotificationModel>?> _readArchive(int generation) async {
    bool overtaken() => generation != _fetchGeneration;
    while (true) {
      await _writesDone();
      final written = <int>{};
      _writtenSince.add(written);
      try {
        final newest = await _repository.getArchive(newest: firstRows);
        if (overtaken()) return null;
        final rows = <int, NotificationModel>{};
        if (newest.length < firstRows) {
          for (final n in newest) {
            rows[n.id] = n;
          }
        } else {
          final visible = _visible(newest);
          // Were they all hidden, it would look like an empty archive.
          if (_allNotifications.isEmpty && visible.isNotEmpty) {
            _allNotifications = visible;
            _readingRest = true;
            _isLoading = false;
            _archiveChanged();
            notifyListeners();
          }
          for (var after = 0;;) {
            final page = await _repository.getArchive(after: after, limit: pageRows);
            if (overtaken()) return null;
            for (final n in page) {
              rows[n.id] = n;
            }
            if (page.length < pageRows) break;
            after = page.last.id;
          }
        }
        if (!await _readAgain(rows, written, overtaken)) continue;
        if (overtaken()) return null;
        return rows.values.toList()
          ..sort((a, b) => a.timestamp != b.timestamp ? b.timestamp.compareTo(a.timestamp) : b.id.compareTo(a.id));
      } finally {
        _writtenSince.removeWhere((other) => identical(other, written));
      }
    }
  }

  /// Brings those of [rows] up to date that changed since they were read. False
  /// when they cannot be read by themselves.
  Future<bool> _readAgain(Map<int, NotificationModel> rows, Set<int> written, bool Function() overtaken) async {
    while (!overtaken()) {
      await _writesDone();
      if (overtaken()) break;
      final ids = {...written, ..._changedRows};
      if (ids.isEmpty) break;
      written.clear();
      _changedRows.clear();
      final now = await _repository.getNotifications(ids);
      if (now == null) return false;
      ids.forEach(rows.remove);
      for (final n in now) {
        rows[n.id] = n;
      }
    }
    return true;
  }

  // --- Live updates ---

  /// What changed since it was last read: all of it, before the first time.
  bool _allChanged = true;
  final Set<int> _changedRows = {};

  /// Something changed that nobody could name; Android is to say what.
  bool _askWhatChanged = false;

  /// What is being read right now. Kept apart: a row can change again meanwhile.
  bool _readingAll = false;
  Set<int> _readingRows = const {};

  /// The [rows] with these ids changed, or are gone; null when it could be any
  /// of them. The next [catchUp] reads them.
  void changed(Set<int>? rows) => rows == null ? _askWhatChanged = true : _changedRows.addAll(rows);

  /// What the user changes, on its way to the database. The screen shows such a
  /// change at once; a read that had not seen it yet would take it back.
  final Set<Future<void>> _writes = {};

  /// For each read under way, the rows the user changed since it began.
  final List<Set<int>> _writtenSince = [];

  Future<T> _write<T>(Iterable<int> ids, Future<T> Function() write) async {
    for (final written in _writtenSince) {
      written.addAll(ids);
    }
    final done = Completer<void>();
    _writes.add(done.future);
    try {
      return await write();
    } finally {
      _writes.remove(done.future);
      done.complete();
    }
  }

  Future<void> _writesDone() async {
    while (_writes.isNotEmpty) {
      await Future.wait(_writes.toList());
    }
  }

  /// Reads once the writes under way are through, and again if the user was
  /// quicker than the read, and what was written makes it [stale].
  Future<T> _readSettled<T>(Future<T> Function() read, bool Function(Set<int> written) stale) async {
    while (true) {
      await _writesDone();
      final written = <int>{};
      _writtenSince.add(written);
      try {
        final rows = await read();
        if (!stale(written)) return rows;
      } finally {
        _writtenSince.removeWhere((other) => identical(other, written));
      }
    }
  }

  /// More changed rows than this are read with all the others.
  static const _manyRows = 2000;

  /// Quietly reads what changed: a new message is one row, however many there
  /// are. The whole archive took most of a second of the screen's time once it
  /// had grown large, for each of them.
  Future<void> catchUp() async {
    // It sees to what changed meanwhile when it comes to its end.
    if (_readingAll) return;
    if (_allChanged || _allNotifications.isEmpty) {
      await fetchNotifications(silent: true);
      return;
    }
    if (!_askWhatChanged && _changedRows.isEmpty) return;
    // A code that is no more must not stay on the screen, wherever it is.
    try {
      if (await _repository.shredExpiredCodesNow() > 0) _askWhatChanged = true;
    } catch (e) {
      debugPrint("Shred pass skipped: $e");
    }
    if (_askWhatChanged && !_readingAll) {
      _askWhatChanged = false;
      final changed = await _repository.archiveChanges();
      if (changed == null || changed.length > _manyRows) {
        await fetchNotifications(silent: true);
        return;
      }
      _changedRows.addAll(changed);
      if (_changedRows.isEmpty) {
        // Time went on all the same: "just now", "Today", the parcels on their way.
        _parcels = null;
        notifyListeners();
        return;
      }
    }
    if (_readingAll || _changedRows.isEmpty) return;
    // Of two that overlap only the newer counts, as with the reloads; it reads
    // what the older one was after as well.
    final generation = ++_fetchGeneration;
    final ids = _readingRows = {..._readingRows, ..._changedRows};
    _changedRows.clear();
    final rows = await _readSettled(() => _repository.getNotifications(ids), (written) => written.any(ids.contains));
    if (generation != _fetchGeneration) return;
    if (rows == null) {
      await fetchNotifications(silent: true);
      return;
    }
    _readingRows = const {};
    _putRows(ids, rows);
    _archiveChanged();
    notifyListeners();
  }

  /// The rows with these [ids] are now [rows], or gone. The list stays in the
  /// order it is read in, newest first.
  void _putRows(Set<int> ids, List<NotificationModel> rows) {
    final now = {
      for (final n in rows)
        if (!_pendingDeletes.containsKey(n.id) && !isHidden(n.packageName)) n.id: n,
    };
    final list = <NotificationModel>[];
    for (final n in _allNotifications) {
      if (!ids.contains(n.id)) {
        list.add(n);
      } else if (now[n.id]?.timestamp == n.timestamp) {
        list.add(now.remove(n.id)!);
      }
    }
    for (final n in now.values.toList()..sort((a, b) => a.id.compareTo(b.id))) {
      final at = list.indexWhere((other) => other.timestamp <= n.timestamp);
      list.insert(at < 0 ? list.length : at, n);
    }
    _allNotifications = list;
  }

  /// What an app is called, for "app:" in a search. The archive knows better
  /// once it is on screen.
  String Function(String packageName) appLabel = KnownApps.labelFor;

  void search(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void filterByApp(String? packageName) {
    _selectedApp = packageName;
    _applyFilters();
    notifyListeners();
  }

  void setFilterMode(String mode) {
    _filterMode = mode;
    _applyFilters();
    notifyListeners();
  }

  /// Feature 3: Filter by tag
  void filterByTag(String? tag) {
    _selectedTag = tag;
    _applyFilters();
    notifyListeners();
  }

  /// Removes a notification from the list now and from the database after
  /// [window], unless [undoDelete] is called first.
  void deleteWithUndo(int id, {Duration window = undoWindow}) {
    final index = _allNotifications.indexWhere((n) => n.id == id);
    if (index == -1) return;
    final item = _allNotifications.removeAt(index);
    _pendingDeletes.remove(id)?.timer.cancel();
    _pendingDeletes[id] = _PendingDelete(
      item: item,
      timer: Timer(window, () => _commitDelete(id)),
    );
    _archiveChanged();
    notifyListeners();
  }

  /// Puts a deleted notification back in its place. False if its undo window
  /// has already closed.
  bool undoDelete(int id) {
    final pending = _pendingDeletes.remove(id);
    if (pending == null) return false;
    pending.timer.cancel();
    if (isHidden(pending.item.packageName)) return true; // Not deleted, and not to be seen.
    _putRows({id}, [pending.item]);
    // Its photo may have come since.
    changed({id});
    _archiveChanged();
    notifyListeners();
    return true;
  }

  /// Commits every pending delete now. Called when the app goes to the
  /// background, so a delete is not lost if Android kills the process before
  /// the undo window closes.
  Future<void> flushPendingDeletes() async {
    for (final id in _pendingDeletes.keys.toList()) {
      await _commitDelete(id);
    }
  }

  bool isPendingDelete(int id) => _pendingDeletes.containsKey(id);

  Future<void> _commitDelete(int id) async {
    final pending = _pendingDeletes.remove(id);
    if (pending == null) return;
    pending.timer.cancel();
    await _write([id], () => _repository.deleteNotification(id));
  }

  @override
  void dispose() {
    for (final pending in _pendingDeletes.values) {
      pending.timer.cancel();
    }
    super.dispose();
  }

  Future<void> deleteNotification(int id) async {
    final success = await _write([id], () => _repository.deleteNotification(id));
    if (success) {
      _allNotifications.removeWhere((n) => n.id == id);
      _archiveChanged();
      notifyListeners();
    }
  }

  /// Deletes everything kept from one app. False when that failed.
  Future<bool> deleteFrom(String packageName) async {
    final deleted = await const ToolsRepository().deleteFrom(packageName);
    await fetchNotifications(silent: true);
    return deleted;
  }

  Future<void> toggleStar(int id) async {
    final index = _allNotifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      final notification = _allNotifications[index];
      final newStarred = !notification.isStarred;
      
      // Optimistic update
      _allNotifications[index] = notification.copyWith(isStarred: newStarred);
      _archiveChanged();
      notifyListeners();
      
      final success = await _write([id], () => _repository.toggleStar(id, newStarred));
      if (!success) {
        // Revert
        _allNotifications[index] = notification;
        _archiveChanged();
        notifyListeners();
      }
    }
  }

  Future<void> markAsRead(int id) => setRead([id], true);

  /// Marks the notifications with these [ids] read or unread, in one step.
  Future<void> setRead(Iterable<int> ids, bool isRead) async {
    final wanted = ids.toSet();
    final changed = <int>[];
    for (var i = 0; i < _allNotifications.length; i++) {
      final n = _allNotifications[i];
      if (n.isRead == isRead || !wanted.contains(n.id)) continue;
      _allNotifications[i] = n.copyWith(isRead: isRead);
      changed.add(n.id);
    }
    if (changed.isEmpty) return;
    _archiveChanged();
    notifyListeners();
    await _write(changed, () => _repository.setRead(changed, isRead));
  }

  /// Reminds of a notification [at] that time, or no longer.
  Future<void> setReminder(int id, DateTime? at) async {
    final index = _allNotifications.indexWhere((n) => n.id == id);
    if (index == -1) return;
    _allNotifications[index] = _allNotifications[index].copyWith(remindAt: () => at?.millisecondsSinceEpoch);
    _archiveChanged();
    notifyListeners();
    await _write([id], () => const ToolsRepository().setReminder(id, at));
  }

  /// Feature 3: Update tags for a notification
  Future<void> updateTags(int id, List<String> tags) async {
    final index = _allNotifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      final tagStr = tags.join(',');
      // Optimistic update
      _allNotifications[index] = _allNotifications[index].copyWith(tags: tagStr);
      _archiveChanged();
      notifyListeners();
      
      await _write([id], () => _repository.updateTags(id, tagStr));
    }
  }

  /// Feature 3: Add a tag to a notification
  Future<void> addTag(int id, String tag) async {
    final index = _allNotifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      final currentTags = _allNotifications[index].tagList;
      if (!currentTags.contains(tag)) {
        currentTags.add(tag);
        await updateTags(id, currentTags);
      }
    }
  }

  /// Feature 3: Remove a tag from a notification
  Future<void> removeTag(int id, String tag) async {
    final index = _allNotifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      final currentTags = _allNotifications[index].tagList;
      currentTags.remove(tag);
      await updateTags(id, currentTags);
    }
  }

  /// The archive itself changed, so everything worked out from it has to be
  /// worked out again. A filter or a search only needs [_applyFilters].
  void _archiveChanged() {
    _parcels = null;
    _payments = null;
    _conversations = null;
    _countByApp = null;
    _appsByActivity = null;
    _allTags = null;
    _applyFilters();
  }

  void _applyFilters() {
    var filtered = List<NotificationModel>.from(_allNotifications);

    // Filter by app
    if (_selectedApp != null) {
      filtered = filtered.where((n) => n.packageName == _selectedApp).toList();
    }

    // Filter by mode
    if (_filterMode == 'starred') {
      filtered = filtered.where((n) => n.isStarred).toList();
    } else if (_filterMode == 'unread') {
      filtered = filtered.where((n) => !n.isRead).toList();
    } else if (_filterMode == 'tagged') {
      filtered = filtered.where((n) => n.tagList.isNotEmpty).toList();
    } else if (_filterMode == 'recalled') {
      // New feature A: only messages their sender tried to take back
      filtered = filtered.where((n) => n.isRecalled).toList();
    } else if (_filterMode == 'reminders') {
      filtered = filtered.where((n) => n.remindAt != null).toList();
    } else if (_filterMode == 'remote') {
      // What came over the Device Bridge.
      filtered = filtered.where((n) => n.sourceDevice != null).toList();
    } else if (_filterMode == 'photos') {
      // Photo vault: only notifications that carried a picture
      filtered = filtered.where((n) => n.hasImage || n.hasFile).toList();
    }

    // Filter by specific tag
    if (_selectedTag != null) {
      filtered = filtered.where((n) => n.tagList.contains(_selectedTag)).toList();
    }

    // New feature: filter by date range
    if (_dateRange != null) {
      final startMillis = _dateRange!.start.millisecondsSinceEpoch;
      // Add a day minus 1ms so the end date is inclusive of the whole day
      final endMillis = DateTime(_dateRange!.end.year, _dateRange!.end.month, _dateRange!.end.day, 23, 59, 59, 999)
          .millisecondsSinceEpoch;
      filtered = filtered.where((n) => n.timestamp >= startMillis && n.timestamp <= endMillis).toList();
    }

    // Search
    final query = SearchQuery.parse(_searchQuery);
    if (!query.isEmpty) filtered = filtered.where((n) => query.matches(n, appLabel)).toList();

    // Sort by timestamp desc
    filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    _filteredNotifications = filtered;
  }
}

class _PendingDelete {
  final NotificationModel item;
  final Timer timer;

  _PendingDelete({required this.item, required this.timer});
}
