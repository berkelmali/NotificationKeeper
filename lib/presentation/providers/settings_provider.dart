import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/tools_repository.dart';
import '../../data/services/alert_permission.dart';
import '../../data/services/backup_service.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider({AlertPermissionService alertPermissionService = const AlertPermissionService()})
      : _alertPermissionService = alertPermissionService;

  final AlertPermissionService _alertPermissionService;

  ThemeMode _themeMode = ThemeMode.dark;
  bool _isLoaded = false;

  // ─── Quiet Hours (Feature 6: Notisave Clone) ───
  bool _quietHoursEnabled = false;
  TimeOfDay _quietHoursStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _quietHoursEnd = const TimeOfDay(hour: 7, minute: 0);

  // ─── Search History (Feature 1: Unique) ───
  List<String> _searchHistory = [];
  static const int _maxSearchHistory = 10;

  // ─── Merged from base.apk (com.example.fluter): Data Hygiene / retention ───
  int _retentionDays = 0; // 0 = keep forever

  // ─── Merged from base.apk (com.example.fluter): Keyword Radar ───
  List<String> _priorityKeywords = [];

  // ─── Merged from base.apk (com.example.fluter): Biometric Vault lock ───
  bool _biometricLockEnabled = false;

  // ─── New feature: instant local alerts for OTP/priority captures ───
  bool _instantAlertsEnabled = true;

  // Whether Android lets the app post those alerts. Assumed yes until checked,
  // so nothing warns before the answer is known.
  AlertPermission _alertPermission = AlertPermission.granted;

  // ─── New feature B: Code Shredder. Minutes a captured verification code is
  // kept before its digits are destroyed. 0 = keep codes (shredder off). ───
  int _otpShredMinutes = 0;

  // ─── Photo vault: keep pictures from notifications. On by default. ───
  bool _capturePhotos = true;

  // ─── First run: the "which apps to keep" step has been answered. ───
  bool _appPickerDone = false;

  // ─── New feature: multi-language support. null = follow system language ───
  Locale? _appLocale;

  // Appearance: true black, and the colour Android takes from the wallpaper.
  bool _blackTheme = false;
  bool _useWallpaperColor = false;
  int? _systemColor;

  bool get blackTheme => _blackTheme;
  bool get useWallpaperColor => _useWallpaperColor;

  /// Whether Android has such a colour (12 and later).
  bool get hasSystemColor => _systemColor != null;

  /// The colour to build the theme from, or null for the app's own.
  int? get wallpaperColor => _useWallpaperColor ? _systemColor : null;

  // Whether Android refuses screenshots of this app. Kept on its side, which
  // has to know before the first frame.
  bool _blockScreenshots = false;
  bool get blockScreenshots => _blockScreenshots;

  Future<void> setBlockScreenshots(bool on) async {
    _blockScreenshots = on;
    notifyListeners();
    await const ToolsRepository().setBlockScreenshots(on);
  }

  // Cards that put notifications together: parcels, and what was spent.
  bool _parcelsCard = false;
  bool _spendingCard = false;
  bool get parcelsCard => _parcelsCard;
  bool get spendingCard => _spendingCard;

  Future<void> setParcelsCard(bool on) async {
    _parcelsCard = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('parcelsCard', on);
  }

  Future<void> setSpendingCard(bool on) async {
    _spendingCard = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('spendingCard', on);
  }

  Future<void> setBlackTheme(bool on) async {
    _blackTheme = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('blackTheme', on);
  }

  Future<void> setUseWallpaperColor(bool on) async {
    _useWallpaperColor = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('useWallpaperColor', on);
  }

  ThemeMode get themeMode => _themeMode;
  bool get isLoaded => _isLoaded;
  bool get quietHoursEnabled => _quietHoursEnabled;
  TimeOfDay get quietHoursStart => _quietHoursStart;
  TimeOfDay get quietHoursEnd => _quietHoursEnd;
  List<String> get searchHistory => _searchHistory;
  int get retentionDays => _retentionDays;
  List<String> get priorityKeywords => _priorityKeywords;
  bool get biometricLockEnabled => _biometricLockEnabled;
  bool get instantAlertsEnabled => _instantAlertsEnabled;
  AlertPermission get alertPermission => _alertPermission;

  /// Alerts are switched on here but Android will not show them.
  bool get alertsBlocked => _instantAlertsEnabled && _alertPermission != AlertPermission.granted;
  int get otpShredMinutes => _otpShredMinutes;
  bool get capturePhotos => _capturePhotos;
  bool get appPickerDone => _appPickerDone;
  Locale? get appLocale => _appLocale;

  Future<void> setAppLocale(Locale? locale) async {
    _appLocale = locale;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (locale == null) {
      await prefs.remove('appLocaleCode');
    } else {
      await prefs.setString('appLocaleCode', locale.languageCode);
    }
  }

  /// Check if quiet hours are currently active
  bool get isQuietHoursActive {
    if (!_quietHoursEnabled) return false;
    final now = TimeOfDay.now();
    final nowMinutes = now.hour * 60 + now.minute;
    final startMinutes = _quietHoursStart.hour * 60 + _quietHoursStart.minute;
    final endMinutes = _quietHoursEnd.hour * 60 + _quietHoursEnd.minute;

    if (startMinutes <= endMinutes) {
      return nowMinutes >= startMinutes && nowMinutes <= endMinutes;
    } else {
      // Overnight range (e.g. 22:00 - 07:00)
      return nowMinutes >= startMinutes || nowMinutes <= endMinutes;
    }
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final themeModeStr = prefs.getString('themeMode') ?? 'dark';
    _themeMode = _themeModeFromString(themeModeStr);
    _blackTheme = prefs.getBool('blackTheme') ?? false;
    _parcelsCard = prefs.getBool('parcelsCard') ?? false;
    _spendingCard = prefs.getBool('spendingCard') ?? false;
    _useWallpaperColor = prefs.getBool('useWallpaperColor') ?? false;
    _systemColor = prefs.getInt('systemColor');
    // It changes with the wallpaper. What it was last time will do until Android answers.
    unawaited(const ToolsRepository().systemColor().then((color) async {
      if (color == null || color == _systemColor) return;
      _systemColor = color;
      notifyListeners();
      await prefs.setInt('systemColor', color);
    }));

    unawaited(const ToolsRepository().blockScreenshots().then((on) {
      if (on == _blockScreenshots) return;
      _blockScreenshots = on;
      notifyListeners();
    }));

    // Quiet Hours
    _quietHoursEnabled = prefs.getBool('quietHoursEnabled') ?? false;
    _quietHoursStart = TimeOfDay(
      hour: prefs.getInt('quietHoursStartHour') ?? 22,
      minute: prefs.getInt('quietHoursStartMinute') ?? 0,
    );
    _quietHoursEnd = TimeOfDay(
      hour: prefs.getInt('quietHoursEndHour') ?? 7,
      minute: prefs.getInt('quietHoursEndMinute') ?? 0,
    );

    // Search History
    _searchHistory = prefs.getStringList('searchHistory') ?? [];

    // Merged from base.apk: Data Hygiene / retention
    _retentionDays = prefs.getInt('retentionDays') ?? 0;

    // Merged from base.apk: Keyword Radar
    _priorityKeywords = prefs.getStringList('priorityKeywords') ?? [];

    // Merged from base.apk: Biometric Vault lock
    _biometricLockEnabled = prefs.getBool('biometricLockEnabled') ?? false;

    // New feature: instant local alerts
    _instantAlertsEnabled = prefs.getBool('instantAlertsEnabled') ?? true;

    // New feature B: Code Shredder window
    _otpShredMinutes = prefs.getInt('otpShredMinutes') ?? 0;

    // Photo vault
    _capturePhotos = prefs.getBool('capturePhotos') ?? true;

    // First-run app picker
    _appPickerDone = prefs.getBool('appPickerDone') ?? false;

    // New feature: multi-language support
    final localeCode = prefs.getString('appLocaleCode');
    _appLocale = localeCode != null ? Locale(localeCode) : null;

    _isLoaded = true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', _themeModeToString(mode));
  }

  // ─── Quiet Hours Methods ───
  Future<void> setQuietHoursEnabled(bool enabled) async {
    _quietHoursEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('quietHoursEnabled', enabled);
  }

  Future<void> setQuietHoursStart(TimeOfDay time) async {
    _quietHoursStart = time;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quietHoursStartHour', time.hour);
    await prefs.setInt('quietHoursStartMinute', time.minute);
  }

  Future<void> setQuietHoursEnd(TimeOfDay time) async {
    _quietHoursEnd = time;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quietHoursEndHour', time.hour);
    await prefs.setInt('quietHoursEndMinute', time.minute);
  }

  // ─── Search History Methods ───
  Future<void> addSearchQuery(String query) async {
    if (query.trim().isEmpty) return;
    _searchHistory.remove(query);
    _searchHistory.insert(0, query);
    if (_searchHistory.length > _maxSearchHistory) {
      _searchHistory = _searchHistory.sublist(0, _maxSearchHistory);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('searchHistory', _searchHistory);
  }

  Future<void> removeSearchQuery(String query) async {
    _searchHistory.remove(query);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('searchHistory', _searchHistory);
  }

  Future<void> clearSearchHistory() async {
    _searchHistory.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('searchHistory', _searchHistory);
  }

  // ─── Merged from base.apk (com.example.fluter): Data Hygiene / retention ───
  /// Persists locally. The caller is also responsible for calling
  /// [NotificationRepository.setRetentionDays] so the native RetentionWorker
  /// picks up the change (see settings_screen.dart, matching the existing
  /// Quiet Hours pattern of provider-persists + repo-pushes-to-native).
  Future<void> setRetentionDays(int days) async {
    _retentionDays = days;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('retentionDays', days);
  }

  // ─── Merged from base.apk (com.example.fluter): Keyword Radar ───
  Future<void> addPriorityKeyword(String keyword) async {
    final kb = keyword.trim();
    if (kb.isEmpty || _priorityKeywords.contains(kb)) return;
    _priorityKeywords.add(kb);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('priorityKeywords', _priorityKeywords);
  }

  Future<void> removePriorityKeyword(String keyword) async {
    _priorityKeywords.remove(keyword);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('priorityKeywords', _priorityKeywords);
  }

  // ─── Merged from base.apk (com.example.fluter): Biometric Vault lock ───
  Future<void> setBiometricLockEnabled(bool enabled) async {
    _biometricLockEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometricLockEnabled', enabled);
  }

  // ─── New feature: instant local alerts. Local persistence only - the caller
  // (settings_screen.dart) is also responsible for calling
  // NotificationRepository.setInstantAlertsEnabled so the native listener picks
  // it up, matching the existing retention/keyword pattern. ───
  Future<void> setInstantAlertsEnabled(bool enabled) async {
    _instantAlertsEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('instantAlertsEnabled', enabled);
  }

  /// Re-reads Android's answer - after returning from its settings, say.
  Future<void> refreshAlertPermission() async {
    _setAlertPermission(await _alertPermissionService.status());
  }

  /// Asks Android to let the alerts through, if they are switched on and not
  /// yet allowed. With [onlyIfNeverAsked] the question comes once per install
  /// (the first start, and the first start after updating from a version that
  /// never asked); a user switching alerts on is asked every time Android
  /// still allows it.
  ///
  /// [always] is for what is a notification whatever is set for alerts: reminders
  /// and the digest.
  Future<AlertPermission> askForAlertPermission({bool onlyIfNeverAsked = false, bool always = false}) async {
    final current = await _alertPermissionService.status();
    if (!_instantAlertsEnabled && !always || current == AlertPermission.granted) {
      _setAlertPermission(current);
      return current;
    }
    final prefs = await SharedPreferences.getInstance();
    if (onlyIfNeverAsked && (prefs.getBool(_alertPermissionAskedKey) ?? false)) {
      _setAlertPermission(current);
      return current;
    }
    await prefs.setBool(_alertPermissionAskedKey, true);
    final answer = await _alertPermissionService.request();
    _setAlertPermission(answer);
    return answer;
  }

  static const _alertPermissionAskedKey = 'alertPermissionAsked';

  void _setAlertPermission(AlertPermission value) {
    if (value == _alertPermission) return;
    _alertPermission = value;
    notifyListeners();
  }

  // ─── New feature B: Code Shredder. Local persistence only - the caller
  // (settings_screen.dart) is also responsible for calling
  // NotificationRepository.setOtpShredMinutes so the native shred worker picks
  // it up, matching the existing retention/keyword/alert pattern. ───
  Future<void> setOtpShredMinutes(int minutes) async {
    _otpShredMinutes = minutes;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('otpShredMinutes', minutes);
  }

  // ─── Photo vault. Local persistence only - the caller also pushes the
  // value to the native listener through NotificationRepository.setCapturePhotos,
  // matching the other settings that the listener reads. ───
  Future<void> setCapturePhotos(bool enabled) async {
    _capturePhotos = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('capturePhotos', enabled);
  }

  /// The choices a backup carries along (see [BackupSettings]).
  BackupSettings get backupSettings => BackupSettings(
        quietHoursEnabled: _quietHoursEnabled,
        quietHoursStart: _quietHoursStart.hour * 60 + _quietHoursStart.minute,
        quietHoursEnd: _quietHoursEnd.hour * 60 + _quietHoursEnd.minute,
        otpShredMinutes: _otpShredMinutes,
        capturePhotos: _capturePhotos,
        instantAlertsEnabled: _instantAlertsEnabled,
        blockScreenshots: _blockScreenshots,
      );

  /// After a restore: takes on what the backup carried, here and on the
  /// native side, as if each had been set by hand in Settings. Anything the
  /// backup lacks stays as it is. Before this, a restore wrote the keywords
  /// and the cleanup period only natively: Settings kept showing the old ones,
  /// and the next keyword added there replaced the restored list.
  Future<void> applyBackup(BackupSettings backup, NotificationRepository repository) async {
    final keywords = backup.priorityKeywords;
    if (keywords != null) {
      _priorityKeywords = List.of(keywords);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('priorityKeywords', _priorityKeywords);
      await repository.updateKeywords(_priorityKeywords);
    }
    final retentionDays = backup.retentionDays;
    if (retentionDays != null) {
      await setRetentionDays(retentionDays);
      await repository.setRetentionDays(retentionDays);
    }
    final quietEnabled = backup.quietHoursEnabled;
    final quietStart = backup.quietHoursStart;
    final quietEnd = backup.quietHoursEnd;
    if (quietEnabled != null && quietStart != null && quietEnd != null) {
      await setQuietHoursEnabled(quietEnabled);
      await setQuietHoursStart(TimeOfDay(hour: quietStart ~/ 60, minute: quietStart % 60));
      await setQuietHoursEnd(TimeOfDay(hour: quietEnd ~/ 60, minute: quietEnd % 60));
      await repository.setQuietHours(quietEnabled, quietStart ~/ 60, quietStart % 60, quietEnd ~/ 60, quietEnd % 60);
    }
    final shredMinutes = backup.otpShredMinutes;
    if (shredMinutes != null) {
      await setOtpShredMinutes(shredMinutes);
      await repository.setOtpShredMinutes(shredMinutes);
    }
    final capturePhotos = backup.capturePhotos;
    if (capturePhotos != null) {
      await setCapturePhotos(capturePhotos);
      await repository.setCapturePhotos(capturePhotos);
    }
    final alerts = backup.instantAlertsEnabled;
    if (alerts != null) {
      await setInstantAlertsEnabled(alerts);
      await repository.setInstantAlertsEnabled(alerts);
    }
    // Only ever switched on: switching it off here takes the vault's PIN.
    if (backup.blockScreenshots == true) await setBlockScreenshots(true);
    notifyListeners();
  }

  Future<void> setAppPickerDone(bool done) async {
    _appPickerDone = done;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('appPickerDone', done);
  }

  ThemeMode _themeModeFromString(String str) {
    switch (str) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      case 'dark':
      default:
        return ThemeMode.dark;
    }
  }

  String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.dark:
        return 'dark';
    }
  }
}
