import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';
import '../util/undo_message.dart';

/// Marks everything on show as read, with a way back. Only what a search or a
/// filter leaves on show is meant, and the button is only there while some of
/// it is unread.
class MarkReadButton extends StatelessWidget {
  final Iterable<NotificationModel> shown;

  const MarkReadButton({super.key, required this.shown});

  void _markRead(BuildContext context, List<int> ids) {
    final provider = context.read<NotificationProvider>();
    provider.setRead(ids, true);
    showUndo(
      ScaffoldMessenger.of(context),
      AppLocalizations.of(context)!.markedReadCount(ids.length),
      () => provider.setRead(ids, false),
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
