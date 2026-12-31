import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../domain/models/notification_model.dart';
import '../../domain/models/app_info_model.dart';
import '../../domain/models/stats_model.dart';

class NotificationRepository {
  static const platform = MethodChannel('com.example.notification_keeper/notifications');

  Future<List<NotificationModel>> getAllNotifications() async {
    try {
      final List<dynamic>? result = await platform.invokeListMethod('getAllNotifications');
      if (result == null) return [];
      return result.map((e) => NotificationModel.fromMap(e as Map<Object?, Object?>)).toList();
    } on PlatformException catch (e) {
      debugPrint("Failed to get notifications: '${e.message}'.");
      return [];
    }
  }

  /// A part of the archive: the [newest] so many, which begins a reading of it,
  /// or [limit] rows [after] the one with that id, in the order of their ids. A
  /// part with fewer rows than were asked for is the last. Unlike the others
  /// here it throws when it fails: an error is not the end of the archive.
  Future<List<NotificationModel>> getArchive({int? newest, int? after, int? limit}) async {
    final rows = await platform.invokeListMethod<Object?>('getAllNotifications', {
      'newest': ?newest,
      'after': ?after,
      'limit': ?limit,
    });
    return [for (final row in rows ?? const <Object?>[]) NotificationModel.fromMap(row as Map<Object?, Object?>)];
  }

  /// The ids of what came, went or changed since the archive was read, or since
  /// this was last asked. Null when that is not known.
  Future<List<int>?> archiveChanges() async {
    try {
      return await platform.invokeListMethod<int>('archiveChanges');
    } on PlatformException catch (e) {
      debugPrint("Failed to ask what changed: '${e.message}'.");
    } on MissingPluginException {
      debugPrint('archiveChanges is not there');
    }
    return null;
  }

  /// Those of [ids] that are still there. Null when they could not be read,
  /// which is not the same as gone.
  Future<List<NotificationModel>?> getNotifications(Set<int> ids) async {
    try {
      final result = await platform.invokeListMethod<Object?>('getNotifications', {'ids': ids.toList()});
      return result?.map((e) => NotificationModel.fromMap(e as Map<Object?, Object?>)).toList();
    } on PlatformException catch (e) {
      debugPrint("Failed to get the changed notifications: '${e.message}'.");
      return null;
    }
  }

  Future<List<NotificationModel>> getNotificationsByApp(String packageName) async {
    try {
      final List<dynamic>? result = await platform.invokeListMethod('getNotificationsByApp', {
        'packageName': packageName,
      });
      if (result == null) return [];
      return result.map((e) => NotificationModel.fromMap(e as Map<Object?, Object?>)).toList();
    } on PlatformException catch (e) {
      debugPrint("Failed to get notifications by app: '${e.message}'.");
      return [];
    }
  }

  Future<StatsModel> getStats() async {
    try {
      final Map<dynamic, dynamic>? result = await platform.invokeMapMethod('getStats');
      if (result == null) {
        return StatsModel(
          totalCount: 0,
          todayCount: 0,
          weekCount: 0,
          appCounts: {},
          dailyCounts: [],
          hourlyCounts: {},
        );
      }

      final appCountsRaw = result['appCounts'] as Map<dynamic, dynamic>? ?? {};
      final appCounts = appCountsRaw.map(
        (key, value) => MapEntry(key.toString(), (value as num?)?.toInt() ?? 0),
      );

      final dailyCountsRaw = result['dailyCounts'] as List<dynamic>? ?? [];
      final dailyCounts = dailyCountsRaw
          .whereType<Map<dynamic, dynamic>>()
          .map((map) => DailyCount(
                date: DateTime.fromMillisecondsSinceEpoch(
                    (map['date'] as num?)?.toInt() ?? 0),
                count: (map['count'] as num?)?.toInt() ?? 0,
              ))
          .toList();

      // Hourly counts for heatmap. The key arrives as an int from the platform
      // codec, but parse defensively: this is now the only stats path in the app
      // (StatsProvider used to carry a second, more tolerant copy of it), and a
      // cast failure here would blank the whole dashboard rather than one number.
      final hourlyCountsRaw = result['hourlyCounts'] as Map<dynamic, dynamic>? ?? {};
      final hourlyCounts = <int, int>{};
      hourlyCountsRaw.forEach((key, value) {
        final hour = key is num ? key.toInt() : int.tryParse(key.toString());
        if (hour != null) hourlyCounts[hour] = (value as num?)?.toInt() ?? 0;
      });

      return StatsModel(
        totalCount: (result['totalCount'] as num?)?.toInt() ?? 0,
        todayCount: (result['todayCount'] as num?)?.toInt() ?? 0,
        weekCount: (result['weekCount'] as num?)?.toInt() ?? 0,
        appCounts: appCounts,
        dailyCounts: dailyCounts,
        hourlyCounts: hourlyCounts,
        otpCountToday: (result['otpCountToday'] as num?)?.toInt() ?? 0,
        priorityCountToday: (result['priorityCountToday'] as num?)?.toInt() ?? 0,
        quietHoursSkippedToday: (result['quietHoursSkippedToday'] as num?)?.toInt() ?? 0,
        recalledTodayCount: (result['recalledTodayCount'] as num?)?.toInt() ?? 0,
      );
    } on PlatformException catch (e) {
      debugPrint("Failed to get stats: '${e.message}'.");
      return StatsModel(
        totalCount: 0,
        todayCount: 0,
        weekCount: 0,
        appCounts: {},
        dailyCounts: [],
        hourlyCounts: {},
      );
    }
  }

  /// Apps for the Apps screen. By default only launcher apps plus anything
  /// already monitored or archived; [includeSystem] adds every installed package.
  Future<List<AppInfoModel>> getMonitoredApps({bool includeSystem = false}) async {
    try {
      final List<dynamic>? result = await platform.invokeListMethod('getMonitoredApps', {
        'includeSystem': includeSystem,
      });
      if (result == null) return [];
      return result.map((e) => AppInfoModel.fromMap(e as Map<Object?, Object?>)).toList();
    } on PlatformException catch (e) {
      debugPrint("Failed to get apps: '${e.message}'.");
      return [];
    }
  }

  /// Opens an app. False when it is no longer on this phone.
  Future<bool> openApp(String packageName) async {
    try {
      return await platform.invokeMethod<bool>('openApp', {'packageName': packageName}) ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to open $packageName: '${e.message}'.");
      return false;
    }
  }

  /// The notification an alert or a widget row was tapped for, if one was. It is
  /// handed out once.
  Future<int?> takeOpenRequest() async {
    try {
      return await platform.invokeMethod<int>('takeOpenRequest');
    } on PlatformException catch (e) {
      debugPrint("Failed to read what to open: '${e.message}'.");
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Opens Android's notification settings for one app.
  Future<bool> openAppNotificationSettings(String packageName) async {
    try {
      final opened = await platform.invokeMethod<bool>('openAppNotificationSettings', {'packageName': packageName});
      return opened ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to open notification settings: '${e.message}'.");
      return false;
    }
  }

  /// The phone's default SMS app, if it has one.
  /// Whether notification access is on, and whether Android is actually
  /// delivering to the listener right now - the two can differ.
  Future<ListenerState> getListenerState() async {
    try {
      final state = await platform.invokeMapMethod<String, Object?>('getListenerState');
      return ListenerState(
        enabled: state?['enabled'] as bool? ?? false,
        connected: state?['connected'] as bool? ?? false,
      );
    } on PlatformException catch (e) {
      debugPrint("Failed to read the listener state: '${e.message}'.");
      return const ListenerState(enabled: true, connected: true);
    } on MissingPluginException {
      return const ListenerState(enabled: true, connected: true);
    }
  }

  /// Asks Android to bind the notification listener again.
  Future<bool> requestListenerRebind() async {
    try {
      return await platform.invokeMethod<bool>('requestListenerRebind') ?? false;
    } on PlatformException catch (e) {
      debugPrint("Rebind request failed: '${e.message}'.");
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// The installed version (from pubspec, through Android), e.g. "2.0.1".
  Future<String?> getAppVersion() async {
    try {
      return await platform.invokeMethod<String>('getAppVersion');
    } on PlatformException catch (e) {
      debugPrint("Failed to read the app version: '${e.message}'.");
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<String?> getDefaultSmsPackage() async {
    try {
      return await platform.invokeMethod<String>('getDefaultSmsPackage');
    } on PlatformException catch (e) {
      debugPrint("Failed to get the SMS app: '${e.message}'.");
      return null;
    }
  }

  /// Switches keeping on or off for one app or many, in one step.
  Future<bool> setAppsMonitored(Iterable<String> packages, bool isMonitored) async {
    try {
      final bool? result = await platform.invokeMethod('setAppsMonitored', {
        'packages': packages.toList(),
        'isMonitored': isMonitored,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to switch apps: '${e.message}'.");
      return false;
    }
  }

  Future<bool> deleteNotification(int id) async {
    try {
      final bool? result = await platform.invokeMethod('deleteNotification', {
        'id': id,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to delete notification: '${e.message}'.");
      return false;
    }
  }

  Future<bool> deleteOlderThan(int days) async {
    try {
      final bool? result = await platform.invokeMethod('deleteOlderThan', {
        'days': days,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to delete old notifications: '${e.message}'.");
      return false;
    }
  }

  Future<bool> deleteAllNotifications() async {
    try {
      final bool? result = await platform.invokeMethod('deleteAllNotifications');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to delete all: '${e.message}'.");
      return false;
    }
  }

  Future<bool> toggleStar(int id, bool isStarred) async {
    try {
      final bool? result = await platform.invokeMethod('toggleStar', {
        'id': id,
        'isStarred': isStarred,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to toggle star: '${e.message}'.");
      return false;
    }
  }

  /// Marks the notifications with these [ids] read or unread, in one step.
  Future<bool> setRead(List<int> ids, bool isRead) async {
    try {
      final bool? result = await platform.invokeMethod('setRead', {
        'ids': ids,
        'isRead': isRead,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to set read: '${e.message}'.");
      return false;
    }
  }

  /// Feature 3: Update tags for a notification
  Future<bool> updateTags(int id, String tags) async {
    try {
      final bool? result = await platform.invokeMethod('updateTags', {
        'id': id,
        'tags': tags,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to update tags: '${e.message}'.");
      return false;
    }
  }

  /// Feature 6: Set quiet hours
  Future<bool> setQuietHours(bool enabled, int startHour, int startMinute, int endHour, int endMinute) async {
    try {
      final bool? result = await platform.invokeMethod('setQuietHours', {
        'enabled': enabled,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to set quiet hours: '${e.message}'.");
      return false;
    }
  }

  /// [format] is 'json' (default) or 'csv' - see merge changelog, feature #4
  Future<String?> exportNotifications({String format = 'json'}) async {
    try {
      final String? path = await platform.invokeMethod('exportNotifications', {
        'format': format,
      });
      return path;
    } on PlatformException catch (e) {
      debugPrint("Failed to export: '${e.message}'.");
      return null;
    }
  }

  Future<bool> isServiceEnabled() async {
    try {
      final bool? result = await platform.invokeMethod('isServiceEnabled');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to check service: '${e.message}'.");
      return false;
    }
  }

  Future<void> openNotificationSettings() async {
    try {
      await platform.invokeMethod('openNotificationSettings');
    } on PlatformException catch (e) {
      debugPrint("Failed to open settings: '${e.message}'.");
    }
  }

  // ─── New feature: per-app temporary snooze ───
  Future<bool> snoozeApp(String packageName, int minutes) async {
    try {
      final bool? result = await platform.invokeMethod('snoozeApp', {
        'packageName': packageName,
        'minutes': minutes,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to snooze app: '${e.message}'.");
      return false;
    }
  }

  Future<bool> unsnoozeApp(String packageName) async {
    try {
      final bool? result = await platform.invokeMethod('unsnoozeApp', {
        'packageName': packageName,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to unsnooze app: '${e.message}'.");
      return false;
    }
  }

  // ─── Merged from base.apk (com.example.fluter): Keyword Radar ───

  /// Push the user's priority-keyword list to the native listener.
  Future<bool> updateKeywords(List<String> keywords) async {
    try {
      final bool? result = await platform.invokeMethod('updateKeywords', {
        'keywords': keywords,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to update keywords: '${e.message}'.");
      return false;
    }
  }

  Future<List<String>> getKeywords() async {
    try {
      final List<dynamic>? result = await platform.invokeListMethod('getKeywords');
      return result?.map((e) => e.toString()).toList() ?? [];
    } on PlatformException catch (e) {
      debugPrint("Failed to get keywords: '${e.message}'.");
      return [];
    }
  }

  // ─── Merged from base.apk (com.example.fluter): automatic retention ("Data Hygiene") ───

  /// [days] of 0 disables automatic cleanup (keep forever).
  Future<bool> setRetentionDays(int days) async {
    try {
      final bool? result = await platform.invokeMethod('setRetentionDays', {
        'days': days,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to set retention: '${e.message}'.");
      return false;
    }
  }

  Future<int> getRetentionDays() async {
    try {
      final int? result = await platform.invokeMethod('getRetentionDays');
      return result ?? 0;
    } on PlatformException catch (e) {
      debugPrint("Failed to get retention: '${e.message}'.");
      return 0;
    }
  }

  // ─── New feature: instant local alert when a code/priority match is captured ───
  Future<bool> setInstantAlertsEnabled(bool enabled) async {
    try {
      final bool? result = await platform.invokeMethod('setInstantAlertsEnabled', {
        'enabled': enabled,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to set instant alerts: '${e.message}'.");
      return false;
    }
  }

  Future<bool> getInstantAlertsEnabled() async {
    try {
      final bool? result = await platform.invokeMethod('getInstantAlertsEnabled');
      return result ?? true;
    } on PlatformException catch (e) {
      debugPrint("Failed to get instant alerts: '${e.message}'.");
      return true;
    }
  }

  // ─── Photo vault ───

  /// Whether pictures from notifications (including WhatsApp/Telegram photo
  /// messages) are copied into the archive. On by default.
  Future<bool> setCapturePhotos(bool enabled) async {
    try {
      final bool? result = await platform.invokeMethod('setCapturePhotos', {
        'enabled': enabled,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to set photo capture: '${e.message}'.");
      return false;
    }
  }

  Future<bool> getCapturePhotos() async {
    try {
      final bool? result = await platform.invokeMethod('getCapturePhotos');
      return result ?? true;
    } on PlatformException catch (e) {
      debugPrint("Failed to get photo capture: '${e.message}'.");
      return true;
    }
  }

  Future<PhotoStorageStats> getPhotoStorageStats() async {
    try {
      final Map<dynamic, dynamic>? result =
          await platform.invokeMapMethod('getPhotoStorageStats');
      return PhotoStorageStats(
        count: (result?['count'] as num?)?.toInt() ?? 0,
        bytes: (result?['bytes'] as num?)?.toInt() ?? 0,
      );
    } on PlatformException catch (e) {
      debugPrint("Failed to get photo stats: '${e.message}'.");
      return const PhotoStorageStats(count: 0, bytes: 0);
    }
  }

  /// Deletes every stored photo but keeps the notifications themselves.
  Future<bool> deleteAllPhotos() async {
    try {
      final bool? result = await platform.invokeMethod('deleteAllPhotos');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint("Failed to delete photos: '${e.message}'.");
      return false;
    }
  }

  // ─── New feature B: Code Shredder (ephemeral verification codes) ───

  /// [minutes] of 0 keeps captured codes forever (shredder disabled).
  /// Returns how many codes the immediate pass wiped, so the UI can tell the
  /// user that shortening the window took effect right away.
  Future<int> setOtpShredMinutes(int minutes) async {
    try {
      final int? shredded = await platform.invokeMethod('setOtpShredMinutes', {
        'minutes': minutes,
      });
      return shredded ?? 0;
    } on PlatformException catch (e) {
      debugPrint("Failed to set shred window: '${e.message}'.");
      return 0;
    }
  }

  Future<int> getOtpShredMinutes() async {
    try {
      final int? result = await platform.invokeMethod('getOtpShredMinutes');
      return result ?? 0;
    } on PlatformException catch (e) {
      debugPrint("Failed to get shred window: '${e.message}'.");
      return 0;
    }
  }

  /// Runs the shred pass on demand (e.g. when the archive is refreshed), so a
  /// code that expired since the last worker tick is gone before it is drawn.
  Future<int> shredExpiredCodesNow() async {
    try {
      final int? shredded = await platform.invokeMethod('shredExpiredCodesNow');
      return shredded ?? 0;
    } on PlatformException catch (e) {
      debugPrint("Failed to shred codes: '${e.message}'.");
      return 0;
    }
  }

  // ─── New feature #1: date-range aware search ───
  Future<List<NotificationModel>> searchWithDateRange(
    String query,
    DateTime start,
    DateTime end,
  ) async {
    try {
      final List<dynamic>? result = await platform.invokeListMethod('searchWithDateRange', {
        'query': query,
        'start': start.millisecondsSinceEpoch,
        'end': end.millisecondsSinceEpoch,
      });
      if (result == null) return [];
      return result.map((e) => NotificationModel.fromMap(e as Map<Object?, Object?>)).toList();
    } on PlatformException catch (e) {
      debugPrint("Failed to search with date range: '${e.message}'.");
      return [];
    }
  }

  // ─── New feature: restore notifications from a backup file ───
  /// Returns the number of notifications successfully restored.
  /// Restores [notifications]; rows already in the archive are skipped.
  Future<RestoreCounts> restoreNotifications(List<Map<String, dynamic>> notifications) async {
    final Object? answer = await platform.invokeMethod('restoreNotifications', {
      'notifications': notifications,
    });
    if (answer is Map) {
      return RestoreCounts(
        restored: (answer['restored'] as num?)?.toInt() ?? 0,
        skipped: (answer['skipped'] as num?)?.toInt() ?? 0,
        rows: answer['rows'] as Int64List?,
      );
    }
    return RestoreCounts(restored: (answer as num?)?.toInt() ?? 0, skipped: 0);
  }

  /// Opens Android's notification settings for this app - the only way back
  /// once its notifications are blocked.
  Future<bool> openOwnNotificationSettings() async {
    try {
      return await platform.invokeMethod<bool>('openAppNotificationSettings') ?? false;
    } on PlatformException catch (e) {
      debugPrint('Could not open notification settings: ${e.message}');
      return false;
    }
  }
}

/// Notification access, and whether Android is delivering to the listener.
class ListenerState {
  final bool enabled;
  final bool connected;

  const ListenerState({required this.enabled, required this.connected});
}

/// What a restore did: rows added, and rows skipped because the archive
/// already had them.
class RestoreCounts {
  final int restored;
  final int skipped;

  /// Where each notification of the backup is in the archive now, in the
  /// backup's order: its files are put there.
  final Int64List? rows;

  const RestoreCounts({required this.restored, required this.skipped, this.rows});
}

/// How much space the photo vault uses, for the storage line in Settings.
class PhotoStorageStats {
  final int count;
  final int bytes;

  const PhotoStorageStats({required this.count, required this.bytes});

  /// Human-readable size: 0 B, 812 KB, 14.3 MB, 1.2 GB.
  String get formattedSize {
    if (bytes < 1024) return '$bytes B';
    const units = ['KB', 'MB', 'GB'];
    var value = bytes / 1024;
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    final digits = value >= 100 || unit == 0 ? 0 : 1;
    return '${value.toStringAsFixed(digits)} ${units[unit]}';
  }
}
