import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../domain/models/notification_model.dart';
import '../theme/app_tokens.dart';
import '../providers/notification_provider.dart';
import '../screens/photo_viewer_screen.dart';
import 'app_icon_widget.dart';
import 'tag_chips.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';

class NotificationDetailSheet extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback? onStarToggle;
  final VoidCallback? onDelete;

  const NotificationDetailSheet({super.key, required this.notification, this.onStarToggle, this.onDelete});

  /// Opens a notification's details from anywhere - the archive or a chat -
  /// with the same star, copy, tag and delete actions, and a real undo.
  static Future<void> show(BuildContext context, NotificationModel notification) {
    final provider = context.read<NotificationProvider>();
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    provider.markAsRead(notification.id);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: Consumer<NotificationProvider>(
          builder: (context, p, _) {
            final updated = p.allNotifications.where((n) => n.id == notification.id).firstOrNull;
            return NotificationDetailSheet(
              notification: updated ?? notification,
              onStarToggle: () => p.toggleStar(notification.id),
              onDelete: () => deleteWithUndo(messenger, p, notification.id, l10n),
            );
          },
        ),
      ),
    );
  }

  /// Deletes with a real undo: the row leaves the list now and the database
  /// only when the snackbar's window closes.
  static void deleteWithUndo(
    ScaffoldMessengerState messenger,
    NotificationProvider provider,
    int id,
    AppLocalizations l10n,
  ) {
    provider.deleteWithUndo(id);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.notificationDeleted),
        duration: NotificationProvider.undoWindow,
        action: SnackBarAction(label: l10n.undoAction, onPressed: () => provider.undoDelete(id)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final tokens = context.tokens;
    final n = notification;
    final locale = Localizations.localeOf(context).toString();
    final date = DateTime.fromMillisecondsSinceEpoch(n.timestamp);
    // Localised order and names ("15 Kasım 2026 Pazar 02:42"), not an English
    // pattern filled with Turkish words.
    final formattedDate = DateFormat.yMMMMEEEEd(locale).add_Hm().format(date);
    final appName = context.appLabel(n.packageName);
    final muted = context.text.bodyMedium?.copyWith(color: cs.onSurfaceVariant);

    Widget infoRow(IconData icon, String text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: cs.onSurfaceVariant),
        const SizedBox(width: Space.sm),
        Expanded(child: Text(text, style: muted)),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.xl)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: Space.md),
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.onSurfaceVariant.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.xl, Space.lg, Space.xl, Space.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AppIconWidget(packageName: n.packageName, appName: appName, size: 44),
                        const SizedBox(width: Space.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(appName, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                              Text(
                                n.packageName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.lg),
                    // "The sender deleted this" is a claim worth spelling out,
                    // including that it is an inference.
                    if (n.isRecalled) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(Space.md),
                        decoration: BoxDecoration(
                          color: tokens.recalledContainer,
                          borderRadius: BorderRadius.circular(Radii.md),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.undo_rounded, size: 18, color: tokens.onRecalledContainer),
                                const SizedBox(width: Space.sm),
                                Expanded(
                                  child: Text(
                                    l10n.recalledBadge,
                                    style: context.text.titleSmall?.copyWith(
                                      color: tokens.onRecalledContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  l10n.recalledAtLabel(
                                    DateFormat.Hm(locale).format(DateTime.fromMillisecondsSinceEpoch(n.recalledAt!)),
                                  ),
                                  style: context.text.labelMedium?.copyWith(color: tokens.onRecalledContainer),
                                ),
                              ],
                            ),
                            const SizedBox(height: Space.sm),
                            Text(
                              l10n.recalledExplanation,
                              style: context.text.bodyMedium?.copyWith(color: tokens.onRecalledContainer, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.md),
                    ],
                    if (n.title != null) ...[
                      Text(n.title!, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: Space.md),
                    ],
                    if (n.content != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(Space.lg),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(Radii.md),
                        ),
                        child: SelectableText(n.content!, style: context.text.bodyLarge),
                      ),
                      const SizedBox(height: Space.md),
                    ],
                    // Tap the photo to open it full screen: it zooms, shares,
                    // and says when the sender deleted the message.
                    if (n.hasImage) ...[
                      Semantics(
                        button: true,
                        label: l10n.sharePhoto,
                        child: GestureDetector(
                          onTap: () => PhotoViewerScreen.open(context, n),
                          child: Hero(
                            tag: PhotoViewerScreen.heroTag(n),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(Radii.md),
                              child: Image.file(
                                File(n.imagePath!),
                                width: double.infinity,
                                height: 220,
                                fit: BoxFit.cover,
                                cacheWidth: 1080,
                                errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.md),
                    ],
                    if (n.subText != null) ...[
                      infoRow(Icons.info_outline_rounded, n.subText!),
                      const SizedBox(height: Space.sm),
                    ],
                    infoRow(Icons.schedule_rounded, formattedDate),
                    const SizedBox(height: Space.lg),
                    Row(
                      children: [
                        Icon(Icons.label_outline_rounded, size: 18, color: cs.onSurfaceVariant),
                        const SizedBox(width: Space.sm),
                        Text(l10n.tagsLabel, style: context.text.titleSmall?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                    const SizedBox(height: Space.sm),
                    TagChips(
                      tags: n.tagList,
                      editable: true,
                      onAddTag: () async {
                        final tag = await showDialog<String>(
                          context: context,
                          builder: (_) => AddTagDialog(
                            existingTags: n.tagList,
                            suggestedTags: [
                              l10n.tagImportant,
                              l10n.tagWork,
                              l10n.tagPersonal,
                              l10n.tagShopping,
                              l10n.tagSocial,
                              l10n.tagNews,
                              l10n.tagFinance,
                              l10n.tagTravel,
                            ],
                          ),
                        );
                        if (tag != null && context.mounted) {
                          Provider.of<NotificationProvider>(context, listen: false).addTag(n.id, tag);
                        }
                      },
                      onRemoveTag: (tag) =>
                          Provider.of<NotificationProvider>(context, listen: false).removeTag(n.id, tag),
                    ),
                    const SizedBox(height: Space.xl),
                    // Star and copy are everyday actions; delete is set apart
                    // and drawn in the error colour, so it is never the thing a
                    // thumb hits by accident.
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: onStarToggle,
                            icon: Icon(n.isStarred ? Icons.star_rounded : Icons.star_outline_rounded),
                            label: Text(n.isStarred ? l10n.unstarAction : l10n.starAction),
                          ),
                        ),
                        const SizedBox(width: Space.sm),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: '${n.title ?? ''}\n${n.content ?? ''}'.trim()));
                              HapticFeedback.selectionClick();
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(content: Text(l10n.copiedToClipboard), duration: const Duration(seconds: 2)),
                                );
                            },
                            icon: const Icon(Icons.content_copy_rounded),
                            label: Text(l10n.copyAction),
                          ),
                        ),
                        const SizedBox(width: Space.sm),
                        IconButton.outlined(
                          tooltip: l10n.deleteAction,
                          onPressed: () {
                            Navigator.pop(context);
                            onDelete?.call();
                          },
                          icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                          style: IconButton.styleFrom(
                            side: BorderSide(color: cs.error),
                            minimumSize: const Size(48, 48),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
