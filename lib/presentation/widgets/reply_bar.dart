import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';

/// Answers a chat through its notification, while that is still there: the chat
/// app sends the answer, just as from the notification itself. Without one
/// there is nothing to answer through, and nothing is shown.
class ReplyBar extends StatefulWidget {
  /// The latest message somebody else wrote.
  final NotificationModel message;

  const ReplyBar({super.key, required this.message});

  @override
  State<ReplyBar> createState() => _ReplyBarState();
}

class _ReplyBarState extends State<ReplyBar> with WidgetsBindingObserver {
  static const _tools = ToolsRepository();
  final _text = TextEditingController();
  bool _open = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _look();
  }

  @override
  void didUpdateWidget(ReplyBar old) {
    super.didUpdateWidget(old);
    if (old.message.id != widget.message.id) _look();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _text.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    final open = await _tools.canReply(widget.message.id);
    if (mounted && open != _open) setState(() => _open = open);
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    final sent = await _tools.reply(widget.message.id, text);
    if (sent) _text.clear();
    if (mounted) setState(() => _sending = false);
    if (!sent) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.replyFailed)));
      unawaited(_look());
    }
  }

  @override
  Widget build(BuildContext context) {
    // What was typed is not taken away when the notification goes.
    if (!_open && _text.text.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: context.colors.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.xs, Space.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: l10n.replyHint),
                ),
              ),
              IconButton(
                tooltip: l10n.replySend,
                icon: const Icon(Icons.send_rounded),
                color: context.colors.primary,
                onPressed: _sending ? null : _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
