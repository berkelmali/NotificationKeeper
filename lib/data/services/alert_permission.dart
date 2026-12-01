import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Whether Android lets the app show its own alerts - the instant alerts for
/// codes and keywords, and the deleted-message alert, are notifications.
enum AlertPermission {
  granted,

  /// Not allowed yet; Android can still ask.
  denied,

  /// Turned down for good, or switched off in Settings: only Android's own
  /// settings screen can change it now.
  blocked,
}

/// From Android 13 an app has to ask before posting notifications, and on any
/// version the user can switch them off. Without the permission the alerts are
/// dropped without a word - nothing fails, nothing is shown - so the app asks,
/// and says so where the alerts are switched on.
class AlertPermissionService {
  const AlertPermissionService();

  Future<AlertPermission> status() => _read(() => Permission.notification.status);

  /// Shows Android's dialog when it still can; otherwise returns the answer
  /// already given.
  Future<AlertPermission> request() async {
    if (!await _canAsk()) return status();
    return _read(() => Permission.notification.request());
  }

  static Future<AlertPermission> _read(Future<PermissionStatus> Function() read) async {
    try {
      final answer = fromStatus(await read());
      // Before Android 13 there is no dialog: notifications that are off can
      // only be turned back on in Settings.
      if (answer == AlertPermission.denied && !await _canAsk()) return AlertPermission.blocked;
      return answer;
    } on MissingPluginException {
      // No platform side (tests, previews): nothing to warn about.
      return AlertPermission.granted;
    } on PlatformException {
      return AlertPermission.granted;
    }
  }

  /// Android 13 (API 33) is where apps started having to ask.
  static Future<bool>? _canAskCache;
  static Future<bool> _canAsk() => _canAskCache ??= () async {
        if (!Platform.isAndroid) return false;
        try {
          return (await DeviceInfoPlugin().androidInfo).version.sdkInt >= 33;
        } catch (_) {
          return true;
        }
      }();

  static AlertPermission fromStatus(PermissionStatus status) => switch (status) {
        PermissionStatus.granted || PermissionStatus.limited || PermissionStatus.provisional => AlertPermission.granted,
        PermissionStatus.denied => AlertPermission.denied,
        PermissionStatus.permanentlyDenied || PermissionStatus.restricted => AlertPermission.blocked,
      };
}
