import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/conversation.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../screens/merge_chat_screen.dart';
import '../theme/app_tokens.dart';
import '../util/undo_message.dart';
import 'chat_avatar.dart';

/// What the user can make of a chat: a name of their own for it, its place in
/// the list, and one chat out of several with the same person.
class ChatArrangeSheet extends StatelessWidget {
  final Conversation chat;

  /// The app around the sheet, which is still there once the sheet has closed.
  final NavigatorState _navigator;
  final ScaffoldMessengerState _messenger;

  const ChatArrangeSheet._(this.chat, this._navigator, this._messenger);

  static Future<void> show(BuildContext context, Conversation chat) {
    final sheet = ChatArrangeSheet._(chat, Navigator.of(context), ScaffoldMessenger.of(context));
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => sheet,
    );
  }

  Future<void> _rename(NotificationProvider provider) async {
    final name = await showDialog<String>(
      context: _navigator.context,
      builder: (_) => _RenameDialog(chat: chat),
    );
    if (name == null) return;
    unawaited(provider.arrangeChats(provider.book.named(chat.key, name.trim() == chat.title ? '' : name)));
  }

  Future<void> _merge(NotificationProvider provider, AppLocalizations l10n) async {
    final other = await _navigator.push(
      MaterialPageRoute<Conversation>(builder: (_) => MergeChatScreen(chat: chat)),
    );
    if (other == null) return;
    final before = provider.book;
    unawaited(provider.arrangeChats(before.merged(chat.key, other.key)));
    showUndo(
      _messenger,
      l10n.chatMerged(other.name, chat.name),
      () => provider.arrangeChats(provider.book.mergedAs(before)),
    );
  }

  void _separate(NotificationProvider provider, AppLocalizations l10n) {
    final before = provider.book;
    provider.arrangeChats(before.separated(chat.key));
    showUndo(
      _messenger,
      l10n.chatSeparated(chat.name),
      () => provider.arrangeChats(provider.book.mergedAs(before)),
    );
  }

  void _hide(NotificationProvider provider, AppLocalizations l10n) {
    provider.arrangeChats(provider.book.withHidden(chat.key, true));
    showUndo(
      _messenger,
      l10n.chatHidden(chat.name),
      () => provider.arrangeChats(provider.book.withHidden(chat.key, false)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.read<NotificationProvider>();

    Widget choice(IconData icon, String label, VoidCallback action, {String? hint}) => ListTile(
          leading: Icon(icon),
          title: Text(label),
          subtitle: hint == null ? null : Text(hint),
          onTap: () {
            Navigator.pop(context);
            action();
          },
        );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: Space.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: ChatAvatar(title: chat.name, packageName: chat.packageName, size: 44),
              title: Text(chat.name, maxLines: 2, overflow: TextOverflow.ellipsis),
              // What it is called where its messages come from.
              subtitle: Text(
                [
                  for (final part in chat.parts)
                    [if (part.title != chat.name || chat.isMerged) part.title, context.appLabel(part.packageName)].join(' · '),
                ].join('\n'),
              ),
            ),
            const Divider(),
            choice(Icons.edit_outlined, l10n.chatRenameAction, () => _rename(provider)),
            if (chat.isPinned)
              choice(Icons.push_pin_rounded, l10n.chatUnpinAction,
                  () => provider.arrangeChats(provider.book.withPinned(chat.key, false)))
            else
              choice(Icons.push_pin_outlined, l10n.chatPinAction,
                  () => provider.arrangeChats(provider.book.withPinned(chat.key, true))),
            if (provider.conversations.length > 1)
              choice(Icons.merge_rounded, l10n.chatMergeAction, () => _merge(provider, l10n), hint: l10n.chatMergeHint),
            if (chat.isMerged) choice(Icons.call_split_rounded, l10n.chatSeparateAction, () => _separate(provider, l10n)),
            if (chat.isHidden)
              choice(Icons.visibility_outlined, l10n.chatUnhideAction,
                  () => provider.arrangeChats(provider.book.withHidden(chat.key, false)))
            else
              choice(Icons.visibility_off_outlined, l10n.chatHideAction, () => _hide(provider, l10n),
                  hint: l10n.chatHideHint),
          ],
        ),
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  final Conversation chat;

  const _RenameDialog({required this.chat});

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  /// Ready to be typed over: most new names have nothing of the old one.
  late final _name = TextEditingController(text: widget.chat.name)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.chat.name.length);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _name.text);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.chatRenameTitle),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 60,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          hintText: widget.chat.title,
          helperText: l10n.chatRenameHint(widget.chat.title),
          helperMaxLines: 3,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancelAction)),
        FilledButton(onPressed: _save, child: Text(MaterialLocalizations.of(context).saveButtonLabel)),
      ],
    );
  }
}
