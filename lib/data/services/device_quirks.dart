import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';

/// Phone makers whose background rules get in the way of a notification
/// listener, so the app can say what to change on that phone specifically.
class DeviceQuirks {
  const DeviceQuirks();

  /// Xiaomi, Redmi and POCO (MIUI / HyperOS): apps without Autostart are
  /// stopped in the background, and their notification listener with them.
  Future<bool> isXiaomiFamily() => _xiaomi ??= () async {
        if (!Platform.isAndroid) return false;
        try {
          final info = await DeviceInfoPlugin().androidInfo;
          const makers = {'xiaomi', 'redmi', 'poco'};
          return makers.contains(info.manufacturer.toLowerCase()) || makers.contains(info.brand.toLowerCase());
        } catch (_) {
          return false;
        }
      }();

  static Future<bool>? _xiaomi;
}
