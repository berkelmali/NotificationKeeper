import 'package:flutter/foundation.dart';
import '../../data/repositories/notification_repository.dart';
import '../../domain/models/app_info_model.dart';
import '../../domain/text/text_folding.dart';

class AppListProvider extends ChangeNotifier {
  final NotificationRepository _repository = NotificationRepository();
  List<AppInfoModel> _allApps = [];
  List<AppInfoModel> _filteredApps = [];
  bool _isLoading = false;
  String _searchQuery = '';
  String _viewMode = 'all'; // all, monitored, unmonitored

  /// How many notifications of each app the archive holds, as of the last
  /// [arrange]; null until then, when the numbers the apps came with count.
  Map<String, int>? _counts;

  // App detection: system packages (navigation-bar overlays, shared libraries
  // and the like) are hidden unless asked for.
  bool _showSystemApps = false;
  bool get showSystemApps => _showSystemApps;

  List<AppInfoModel> get apps => _filteredApps;
  List<AppInfoModel> get allApps => _allApps;
  bool get isLoading => _isLoading;
  String get viewMode => _viewMode;
  int get monitoredCount => _allApps.where((a) => a.isMonitored).length;
  int get totalCount => _allApps.length;

  Future<void> fetchApps() async {
    _isLoading = true;
    notifyListeners();
    try {
      _allApps = await _repository.getMonitoredApps(includeSystem: _showSystemApps);
      _counts = null;
      _applyFilters();
    } catch (e) {
      debugPrint("Error fetching apps: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Looks for apps that were installed or removed since. The list on show
  /// stays as it is meanwhile, and when nothing changed.
  Future<void> refresh() async {
    if (_isLoading || _allApps.isEmpty) return;
    final apps = await _repository.getMonitoredApps(includeSystem: _showSystemApps);
    if (apps.isEmpty || setEquals({for (final a in apps) a.packageName}, {for (final a in _allApps) a.packageName})) return;
    _allApps = apps;
    _applyFilters();
    notifyListeners();
  }

  Future<void> setShowSystemApps(bool show) async {
    if (_showSystemApps == show) return;
    _showSystemApps = show;
    await fetchApps();
  }

  /// Puts the list in order again: kept apps first, the busiest of them by
  /// [counts] at the top. For when it is opened. While somebody is looking at
  /// it nothing moves, or an app switched off by mistake would jump out of
  /// sight the moment it is touched.
  void arrange(Map<String, int> counts) {
    _counts = counts;
    _applyFilters();
    notifyListeners();
  }

  void search(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void setViewMode(String mode) {
    _viewMode = mode;
    _applyFilters();
    notifyListeners();
  }

  Future<void> toggleApp(String packageName, bool isMonitored) => _setMonitored([packageName], isMonitored);

  Future<void> setAllMonitored(bool isMonitored) =>
      _setMonitored(_allApps.map((app) => app.packageName), isMonitored);

  /// Starts monitoring every app in [packages] (the first-run picker), and
  /// waits until they are saved, so the listener keeps their next notification.
  Future<void> monitorApps(Iterable<String> packages) => _setMonitored(packages, true);

  /// Shown at once, saved in one step however many apps there are, and taken
  /// back if it could not be saved.
  Future<void> _setMonitored(Iterable<String> packages, bool isMonitored) async {
    final wanted = packages.toSet();
    final changed = _showMonitored(wanted, isMonitored);
    if (!await _repository.setAppsMonitored(wanted, isMonitored)) _showMonitored(changed, !isMonitored);
  }

  /// Returns the apps this changed.
  Set<String> _showMonitored(Set<String> packages, bool isMonitored) {
    final changed = {
      for (final app in _allApps)
        if (app.isMonitored != isMonitored && packages.contains(app.packageName)) app.packageName,
    };
    _change(changed, (app) => app.copyWith(isMonitored: isMonitored));
    return changed;
  }

  /// Changes the apps in [packages] where they stand, without moving them.
  void _change(Set<String> packages, AppInfoModel Function(AppInfoModel) change) {
    if (packages.isEmpty) return;
    AppInfoModel changed(AppInfoModel app) => packages.contains(app.packageName) ? change(app) : app;
    _allApps = _allApps.map(changed).toList();
    _filteredApps = _filteredApps.map(changed).toList();
    notifyListeners();
  }

  // ─── New feature: per-app temporary snooze ───
  Future<void> snoozeApp(String packageName, int minutes) async {
    final success = await _repository.snoozeApp(packageName, minutes);
    if (success) {
      final until = DateTime.now().add(Duration(minutes: minutes));
      _change({packageName}, (app) => app.copyWith(snoozedUntil: until));
    }
  }

  Future<void> unsnoozeApp(String packageName) async {
    final success = await _repository.unsnoozeApp(packageName);
    if (success) _change({packageName}, (app) => app.copyWith(clearSnooze: true));
  }

  void _applyFilters() {
    var filtered = List<AppInfoModel>.from(_allApps);

    // Filter by mode
    if (_viewMode == 'monitored') {
      filtered = filtered.where((a) => a.isMonitored).toList();
    } else if (_viewMode == 'unmonitored') {
      filtered = filtered.where((a) => !a.isMonitored).toList();
    }

    // Search
    final query = foldText(_searchQuery.trim());
    if (query.isNotEmpty) {
      filtered = filtered
          .where((a) => foldText(a.appName).contains(query) || a.packageName.toLowerCase().contains(query))
          .toList();
    }

    // Kept apps first, the busiest at the top - the ones worth a look - then
    // everything else alphabetically, to scan for one to switch on.
    filtered.sort((a, b) {
      if (a.isMonitored != b.isMonitored) return a.isMonitored ? -1 : 1;
      if (a.isMonitored) {
        final byCount = _countOf(b).compareTo(_countOf(a));
        if (byCount != 0) return byCount;
      }
      return foldText(a.appName).compareTo(foldText(b.appName));
    });

    _filteredApps = filtered;
  }

  int _countOf(AppInfoModel app) {
    final counts = _counts;
    return counts == null ? app.notificationCount : counts[app.packageName] ?? 0;
  }
}
