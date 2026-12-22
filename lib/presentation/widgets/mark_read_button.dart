import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';

/// Marks everything on show as read, with a way back. Only what a search or a
/// filter leaves on show is meant, and the button is only there while some of
/// it is unread.
class MarkReadButton extends StatelessWidget {
  final Iterable<NotificationModel> shown;

  const MarkReadButton({super.key, required this.shown});

  void _markRead(BuildContext context, List<int> ids) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.read<NotificationProvider>();
    provider.setRead(ids, true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.markedReadCount(ids.length)),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(label: l10n.undoAction, onPressed: () => provider.setRead(ids, false)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final unread = [for (final n in shown) if (!n.isRead) n.id];
    if (unread.isEmpty) return const SizedBox.shrink();
    return IconButton(
      tooltip: AppLocalizations.of(context)!.markAllReadAction,
      icon: const Icon(Icons.done_all_rounded),
      onPressed: () => _markRead(context, unread),
    );
  }
}
