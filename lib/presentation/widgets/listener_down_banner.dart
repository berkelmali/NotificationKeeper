import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/services/device_quirks.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/listener_status_provider.dart';
import '../theme/app_tokens.dart';

/// Across the top of every tab while notifications are not reaching the app:
/// what is wrong, what to change on this phone, and a way to try again.
class ListenerDownBanner extends StatefulWidget {
  const ListenerDownBanner({super.key});

  @override
  State<ListenerDownBanner> createState() => _ListenerDownBannerState();
}

class _ListenerDownBannerState extends State<ListenerDownBanner> {
  late final Future<bool> _xiaomi = const DeviceQuirks().isXiaomiFamily();
  bool _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    await context.read<ListenerStatusProvider>().check();
    if (mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final onBanner = cs.onErrorContainer;
    final buttonStyle = TextButton.styleFrom(foregroundColor: onBanner);

    return Material(
      color: cs.errorContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.sm, Space.xs),
          child: FutureBuilder<bool>(
            future: _xiaomi,
            builder: (context, snapshot) {
              final xiaomi = snapshot.data ?? false;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.notifications_paused_rounded, color: onBanner),
                      const SizedBox(width: Space.md),
                      Expanded(
                        child: Text(
                          l10n.listenerDownTitle,
                          style: context.text.titleSmall?.copyWith(color: onBanner, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.xs),
                  Padding(
                    padding: const EdgeInsets.only(right: Space.sm),
                    child: Text(
                      xiaomi ? l10n.listenerDownBodyXiaomi : l10n.listenerDownBody,
                      style: context.text.bodySmall?.copyWith(color: onBanner),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Wrap(
                      spacing: Space.xs,
                      children: [
                        TextButton(
                          style: buttonStyle,
                          // On Xiaomi, Autostart and Battery saver both live on
                          // the app's own settings page.
                          onPressed: xiaomi ? openAppSettings : NotificationRepository().openNotificationSettings,
                          child: Text(xiaomi ? l10n.appSettingsAction : l10n.notificationAccessTitle),
                        ),
                        TextButton(
                          style: buttonStyle,
                          onPressed: _retrying ? null : _retry,
                          child: Text(l10n.listenerRetryAction),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
