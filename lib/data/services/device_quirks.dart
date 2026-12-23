import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import '../../l10n/generated/app_localizations.dart';

/// Phone makers whose background rules get in the way of a notification
/// listener, so the app can say what to change on that phone specifically.
enum PhoneMaker {
  /// MIUI / HyperOS: apps without Autostart are stopped in the background, and
  /// their notification listener with them.
  xiaomi({'xiaomi', 'redmi', 'poco'}),

  /// Puts apps that are not opened for a while to sleep.
  samsung({'samsung'}),

  /// EMUI / MagicOS: "App launch" decides whether an app may run in the background.
  huawei({'huawei', 'honor'}),

  /// ColorOS / OxygenOS / realme UI: auto-launch, and background activity.
  oppo({'oppo', 'oneplus', 'realme'}),

  /// Funtouch OS / OriginOS: autostart, and high background power use.
  vivo({'vivo', 'iqoo'});

  final Set<String> names;

  const PhoneMaker(this.names);

  static PhoneMaker? of(String manufacturer, String brand) => values
      .where((m) => m.names.contains(manufacturer.toLowerCase()) || m.names.contains(brand.toLowerCase()))
      .firstOrNull;

  String whatToChange(AppLocalizations l10n) => switch (this) {
        xiaomi => l10n.keepRunningBody,
        samsung => l10n.keepRunningSamsung,
        huawei => l10n.keepRunningHuawei,
        oppo => l10n.keepRunningOppo,
        vivo => l10n.keepRunningVivo,
      };
}

class DeviceQuirks {
  const DeviceQuirks();

  /// Null on phones that leave apps alone.
  Future<PhoneMaker?> maker() => _maker ??= () async {
        if (!Platform.isAndroid) return null;
        try {
          final info = await DeviceInfoPlugin().androidInfo;
          return PhoneMaker.of(info.manufacturer, info.brand);
        } catch (_) {
          return null;
        }
      }();

  static Future<PhoneMaker?>? _maker;
}
