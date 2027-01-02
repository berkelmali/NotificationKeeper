import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../domain/models/notification_model.dart';
import '../theme/app_tokens.dart';
import '../providers/notification_provider.dart';
import '../screens/conversation_screen.dart';
import '../util/copy_notification.dart';
import '../util/kept_media.dart';
import '../util/message_label.dart';
import '../util/open_app.dart';
import '../util/allow_notifications.dart';
import '../util/reminder.dart';
import '../util/undo_message.dart';
import '../../domain/text/message_text.dart';
import 'app_icon_widget.dart';
import 'find_media_sheet.dart';
import 'kept_file_tile.dart';
import 'kept_picture.dart';
import 'link_chips.dart';
import 'tag_chips.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';

class NotificationDetailSheet extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback? onStarToggle;
  final VoidCallback? onDelete;

  /// Shows a message where it was said; null when it is no message, or its chat
  /// is what is open already.
  final VoidCallback? onShowInChat;

  const NotificationDetailSheet({
    super.key,
    required this.notification,
    this.onStarToggle,
    this.onDelete,
    this.onShowInChat,
  });

  /// Opens a notification's details from anywhere - the archive or a chat -
  /// with the same star, copy, tag and delete actions, and a real undo. From
  /// anywhere but the chat itself ([inChat]) it also leads to the message there.
  static Future<void> show(BuildContext context, NotificationModel notification, {bool inChat = false}) {
    final provider = context.read<NotificationProvider>();
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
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
            final chat = inChat ? null : p.chatWith(notification.id);
            return NotificationDetailSheet(
              notification: updated ?? notification,
              onStarToggle: () => p.toggleStar(notification.id),
              onDelete: () => deleteWithUndo(messenger, p, notification.id, l10n),
              onShowInChat: chat == null
                  ? null
                  : () {
                      navigator.pop();
                      ConversationScreen.open(navigator.context, chat, messageId: notification.id);
                    },
            );
          },
        ),
      ),
    );
  }

  /// Deletes with a real undo: the row leaves the list now, and the database a
  /// moment after the snackbar with the Undo button has gone.
  static void deleteWithUndo(
    ScaffoldMessengerState messenger,
    NotificationProvider provider,
    int id,
    AppLocalizations l10n,
  ) {
    final window = undoWindow(messenger.context);
    provider.deleteWithUndo(id, window: window);
    showUndo(
      messenger,
      l10n.notificationDeleted,
      () => provider.undoDelete(id),
      // The delete becomes final a moment after the button has gone.
      time: window - const Duration(seconds: 1),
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
                        const SizedBox(width: Space.sm),
                        IconButton(
                          tooltip: l10n.openAppAction(appName),
                          onPressed: () => openApp(context, n.packageName),
                          icon: const Icon(Icons.open_in_new_rounded),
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
                                    deletedLabel(n, l10n),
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
                        child: SelectionArea(child: Text(n.content!, style: context.text.bodyLarge)),
                      ),
                      const SizedBox(height: Space.md),
                    ],
                    LinkChips(text: n.content),
                    if (n.isEdited) ...[
                      _EarlierTexts(texts: n.earlierTexts),
                      const SizedBox(height: Space.md),
                    ],
                    if (n.hasImage) ...[
                      KeptPictureButton(picture: KeptPicture(notification: n, height: 220, cacheWidth: 1080)),
                      const SizedBox(height: Space.md),
                    ],
                    if (n.sourceDevice == null && !n.hasImage && !n.hasFile && !n.isOwn && announcesMedia(n.content ?? '')) ...[
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => FindMediaSheet.show(context, n),
                          icon: const Icon(Icons.image_search_rounded),
                          label: Text(l10n.findMediaAction),
                        ),
                      ),
                      const SizedBox(height: Space.md),
                    ],
                    if (n.hasFile && !(n.isVideo && n.hasImage)) ...[
                      KeptFileTile(notification: n),
                      const SizedBox(height: Space.md),
                    ],
                    if (n.hasFile) ...[
                      Wrap(
                        spacing: Space.sm,
                        children: [
                          TextButton.icon(
                            onPressed: () => saveKept(context, [n]),
                            icon: const Icon(Icons.download_rounded),
                            label: Text(l10n.fileSaveAction),
                          ),
                          TextButton.icon(
                            onPressed: () => shareKept([n]),
                            icon: const Icon(Icons.share_rounded),
                            label: Text(l10n.shareAction),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.sm),
                    ],
                    // Only a file from the chat app's folder has its name.
                    if (n.attachmentName != null && (n.hasFile || n.hasImage)) ...[
                      infoRow(Icons.folder_open_rounded, l10n.fileMatchedByTime(n.attachmentName!)),
                      const SizedBox(height: Space.sm),
                    ],
                    if (n.sourceDevice case final device?) ...[
                      infoRow(Icons.phonelink_rounded, l10n.fromDevice(device)),
                      const SizedBox(height: Space.sm),
                    ],
                    if (n.isOwn) ...[
                      infoRow(Icons.reply_rounded, l10n.ownReplyLabel),
                      const SizedBox(height: Space.sm),
                    ],
                    if (n.subText != null) ...[
                      infoRow(Icons.info_outline_rounded, n.subText!),
                      const SizedBox(height: Space.sm),
                    ],
                    infoRow(Icons.schedule_rounded, formattedDate),
                    if (!n.isOwn) ...[
                      const SizedBox(height: Space.sm),
                      _Reminder(notification: n),
                    ],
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
                          unawaited(Provider.of<NotificationProvider>(context, listen: false).addTag(n.id, tag));
                        }
                      },
                      onRemoveTag: (tag) =>
                          Provider.of<NotificationProvider>(context, listen: false).removeTag(n.id, tag),
                    ),
                    const SizedBox(height: Space.xl),
                    if (onShowInChat != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: onShowInChat,
                          icon: const Icon(Icons.forum_outlined),
                          label: Text(l10n.showInChatAction),
                        ),
                      ),
                      const SizedBox(height: Space.sm),
                    ],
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
                            onPressed: () => copyNotification(context, n),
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

/// Reminds of a notification later, or takes that back.
class _Reminder extends StatelessWidget {
  final NotificationModel notification;

  const _Reminder({required this.notification});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.read<NotificationProvider>();
    final at = notification.remindAt;
    if (at == null) {
      return ActionChip(
        avatar: const Icon(Icons.alarm_add_rounded),
        label: Text(l10n.remindMeAction),
        onPressed: () async {
          final time = await pickReminder(context);
          if (time == null) return;
          await provider.setReminder(notification.id, time);
          if (context.mounted) await allowNotifications(context);
        },
      );
    }
    final locale = Localizations.localeOf(context).toString();
    return InputChip(
      avatar: const Icon(Icons.alarm_rounded),
      label: Text(l10n.remindAtLabel(reminderLabel(DateTime.fromMillisecondsSinceEpoch(at), locale))),
      deleteButtonTooltipMessage: l10n.remindCancel,
      onDeleted: () => provider.setReminder(notification.id, null),
    );
  }
}

/// What a message said before its sender edited it, from the original to the
/// text before the present one, which stands above.
class _EarlierTexts extends StatelessWidget {
  final List<String> texts;

  const _EarlierTexts({required this.texts});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.edit_rounded, size: 18, color: cs.onSurfaceVariant),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(
                  l10n.editedTitle,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          for (final (i, text) in texts.indexed) ...[
            const SizedBox(height: Space.md),
            Text(
              i == 0 ? l10n.editedOriginal : l10n.editedVersion(i),
              style: context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            SelectionArea(child: Text(text, style: context.text.bodyLarge)),
          ],
        ],
      ),
    );
  }
}
