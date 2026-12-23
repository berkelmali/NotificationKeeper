import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/services/alert_permission.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/settings_provider.dart';

/// For a reminder or a digest, which are notifications of this app: asks for
/// what Android wants for them, and says so when they are blocked. Until they
/// no longer are, what is due waits (see Planner.kt).
Future<void> allowNotifications(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final answer = await context.read<SettingsProvider>().askForAlertPermission(always: true);
  if (answer == AlertPermission.granted || !context.mounted) return;
  final settings = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.notificationsBlockedTitle),
      content: Text(l10n.notificationsBlockedBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelAction)),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.alertsAllowAction)),
      ],
    ),
  );
  if (settings == true) await NotificationRepository().openOwnNotificationSettings();
}
