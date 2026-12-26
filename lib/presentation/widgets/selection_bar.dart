import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/copy_notification.dart';
import '../util/undo_message.dart';

/// What can be done with the notifications that were picked, across the bottom.
class SelectionBar extends StatelessWidget {
  final List<NotificationModel> picked;
  final VoidCallback onDone;

  const SelectionBar({super.key, required this.picked, required this.onDone});

  void _delete(BuildContext context) {
    final provider = context.read<NotificationProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final window = undoWindow(context);
    final ids = [for (final n in picked) n.id];
    for (final id in ids) {
      provider.deleteWithUndo(id, window: window);
    }
    showUndo(
      messenger,
      AppLocalizations.of(context)!.selectionDeleted(ids.length),
      () => ids.forEach(provider.undoDelete),
      time: window - const Duration(seconds: 1),
    );
    onDone();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final provider = context.read<NotificationProvider>();
    final allStarred = picked.every((n) => n.isStarred);
    final allRead = picked.every((n) => n.isRead);

    return Material(
      color: cs.secondaryContainer,
      child: SafeArea(
        top: false,
        bottom: false,
        child: IconTheme(
          data: IconThemeData(color: cs.onSecondaryContainer),
          child: Row(
            children: [
              IconButton(tooltip: l10n.closeAction, icon: const Icon(Icons.close_rounded), onPressed: onDone),
              Expanded(
                child: Text(
                  l10n.selectedCount(picked.length),
                  style: context.text.titleMedium?.copyWith(color: cs.onSecondaryContainer),
                ),
              ),
              IconButton(
                tooltip: l10n.copyTextAction,
                icon: const Icon(Icons.content_copy_rounded),
                onPressed: () {
                  copyNotifications(context, picked);
                  onDone();
                },
              ),
              IconButton(
                tooltip: allRead ? l10n.markUnreadAction : l10n.markAllReadAction,
                icon: Icon(allRead ? Icons.mark_email_unread_outlined : Icons.done_all_rounded),
                onPressed: () {
                  provider.setRead([for (final n in picked) n.id], !allRead);
                  onDone();
                },
              ),
              IconButton(
                tooltip: allStarred ? l10n.unstarAction : l10n.starAction,
                icon: Icon(allStarred ? Icons.star_rounded : Icons.star_outline_rounded),
                onPressed: () {
                  for (final n in picked) {
                    if (n.isStarred == allStarred) provider.toggleStar(n.id);
                  }
                  onDone();
                },
              ),
              IconButton(
                tooltip: l10n.deleteAction,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _delete(context),
              ),
              const SizedBox(width: Space.xs),
            ],
          ),
        ),
      ),
    );
  }
}
