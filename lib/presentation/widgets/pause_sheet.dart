import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/app_info_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_list_provider.dart';
import '../theme/app_tokens.dart';
import '../util/chat_time.dart';
import 'app_icon_widget.dart';

/// Stops saving an app's notifications for a while, straight from the list.
Future<void> showPauseSheet(BuildContext context, AppInfoModel app) {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final provider = context.read<AppListProvider>();
  final locale = Localizations.localeOf(context).toString();
  final paused = app.isSnoozed;

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      Widget choice(IconData icon, String label, String done, VoidCallback act) => ListTile(
            leading: Icon(icon),
            title: Text(label),
            onTap: () {
              Navigator.pop(ctx);
              act();
              messenger.showSnackBar(SnackBar(content: Text(done)));
            },
          );
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: AppIconWidget(packageName: app.packageName, appName: app.appName, size: 40),
                title: Text(app.appName),
                subtitle: Text(paused ? l10n.pausedUntil(pauseEnd(app.snoozedUntil!, locale)) : l10n.pauseExplained),
              ),
              for (final (minutes, label) in [
                (60, l10n.snooze1Hour),
                (480, l10n.snooze8Hours),
                (1440, l10n.snooze24Hours),
              ])
                choice(Icons.pause_circle_outline_rounded, label, l10n.appSnoozed(app.appName),
                    () => provider.snoozeApp(app.packageName, minutes)),
              if (paused)
                choice(Icons.play_circle_outline_rounded, l10n.cancelSnooze, l10n.appUnsnoozed(app.appName),
                    () => provider.unsnoozeApp(app.packageName)),
              const SizedBox(height: Space.sm),
            ],
          ),
        ),
      );
    },
  );
}
