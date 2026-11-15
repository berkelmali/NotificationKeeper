import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../domain/models/conversation.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/chat_time.dart';
import '../widgets/chat_avatar.dart';
import '../widgets/notification_detail_sheet.dart';
import 'photo_viewer_screen.dart';

/// One conversation read like a chat: bubbles oldest to newest, a label between
/// days, photos inline, and a message its sender deleted marked as such - the
/// moment this app exists for.
///
/// It reads the archive live, so starring or deleting a message from its
/// details shows up here at once. Opening the chat marks it read.
class ConversationScreen extends StatefulWidget {
  final String packageName;
  final String title;

  const ConversationScreen({super.key, required this.packageName, required this.title});

  static Future<void> open(BuildContext context, Conversation conversation) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationScreen(packageName: conversation.packageName, title: conversation.title),
      ),
    );
  }

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<NotificationProvider>();
      for (final m in _find(provider)?.messages ?? const <NotificationModel>[]) {
        if (!m.isRead) provider.markAsRead(m.id);
      }
    });
  }

  Conversation? _find(NotificationProvider provider) {
    final key = Conversation.keyFor(widget.packageName, widget.title);
    final all = Conversation.group(provider.allNotifications.where((n) => !provider.isPendingDelete(n.id)));
    for (final c in all) {
      if (c.key == key) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<NotificationProvider>();
    final conversation = _find(provider);
    final messages = conversation?.messages ?? const <NotificationModel>[];
    final locale = Localizations.localeOf(context).toString();
    final now = DateTime.now();
    final group = conversation?.isGroup ?? false;

    // Newest first, because the list is reversed: it opens at the bottom, on
    // the latest message, the way a chat does.
    final items = <Object>[];
    for (var i = messages.length - 1; i >= 0; i--) {
      final m = messages[i];
      items.add(m);
      final day = DateTime.fromMillisecondsSinceEpoch(m.timestamp);
      final older = i > 0 ? DateTime.fromMillisecondsSinceEpoch(messages[i - 1].timestamp) : null;
      if (older == null || daysAgo(older, day) != 0) items.add(chatDay(day, now, l10n, locale));
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            ChatAvatar(title: widget.title, packageName: widget.packageName, size: 40),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
                  Text(
                    '${context.appLabel(widget.packageName)} · ${l10n.chatMessageCount(messages.length)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: ListView.builder(
        reverse: true,
        // Clear of the gesture bar: Android draws apps edge to edge.
        padding: EdgeInsets.fromLTRB(Space.md, Space.md, Space.md, Space.lg + MediaQuery.paddingOf(context).bottom),
        itemCount: items.length,
        itemBuilder: (context, i) {
          final item = items[i];
          if (item is String) return _DaySeparator(label: item);
          final m = item as NotificationModel;
          // In a group, name the sender when the speaker changes.
          final next = i + 1 < items.length && items[i + 1] is NotificationModel ? items[i + 1] as NotificationModel : null;
          final showSender = group && (next == null || next.messagingUser != m.messagingUser);
          return _Bubble(message: m, showSender: showSender);
        },
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  final String label;

  const _DaySeparator({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.md),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.xs),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: Text(
            label,
            style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final NotificationModel message;
  final bool showSender;

  const _Bubble({required this.message, required this.showSender});

  /// Chat apps put "📷 Photo" in the text of a photo message; with the photo
  /// itself in the bubble, that line only repeats it.
  static bool _isPhotoPlaceholder(String text) => RegExp(r'^\s*📷').hasMatch(text) && text.length <= 24;

  void _copyCode(BuildContext context, String code) {
    final l10n = AppLocalizations.of(context)!;
    Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.copiedLabel), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final tokens = context.tokens;
    final m = message;
    final locale = Localizations.localeOf(context).toString();
    final time = DateFormat.Hm(locale).format(DateTime.fromMillisecondsSinceEpoch(m.timestamp));
    var text = (m.content ?? '').trim();
    if (m.hasImage && _isPhotoPlaceholder(text)) text = '';
    final sender = m.messagingUser?.trim();
    final code = m.isOtp && !m.codeShredded ? m.extractedCode : null;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.8;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Material(
            color: cs.surfaceContainerHigh,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(Radii.lg),
                topRight: Radius.circular(Radii.lg),
                bottomRight: Radius.circular(Radii.lg),
                bottomLeft: Radius.circular(6),
              ),
              side: m.isRecalled ? BorderSide(color: tokens.recalled, width: 1.5) : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => NotificationDetailSheet.show(context, m),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, Space.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showSender && sender != null && sender.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          sender,
                          style: context.text.labelLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w700),
                        ),
                      ),
                    if (m.hasImage)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.xs, bottom: Space.xs),
                        child: GestureDetector(
                          onTap: () => PhotoViewerScreen.open(context, m),
                          child: Hero(
                            tag: PhotoViewerScreen.heroTag(m),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(Radii.md),
                              child: Image.file(
                                File(m.imagePath!),
                                width: 240,
                                height: 180,
                                fit: BoxFit.cover,
                                cacheWidth: 720,
                                semanticLabel: l10n.chatPhoto,
                                errorBuilder: (context, error, stack) => const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (text.isNotEmpty) Text(text, style: context.text.bodyLarge),
                    if (code != null)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.sm),
                        child: ActionChip(
                          avatar: const Icon(Icons.content_copy_rounded),
                          label: Text(code, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
                          tooltip: l10n.chatCopyCode(code),
                          onPressed: () => _copyCode(context, code),
                        ),
                      ),
                    const SizedBox(height: Space.xs),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: Space.xs,
                      children: [
                        if (m.isRecalled) ...[
                          Icon(Icons.undo_rounded, size: 16, color: tokens.recalled),
                          Text(
                            l10n.chatDeletedBySender,
                            style: context.text.labelMedium?.copyWith(color: tokens.recalled, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: Space.xs),
                        ],
                        if (m.isStarred) Icon(Icons.star_rounded, size: 16, color: cs.primary),
                        Text(time, style: context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
