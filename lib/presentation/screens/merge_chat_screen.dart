import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/conversation.dart';
import '../../domain/text/text_folding.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_search_field.dart';
import '../widgets/chat_avatar.dart';
import '../widgets/highlighted_text.dart';

/// Picks the chat that is with the same person as [chat]. Those that are called
/// alike come first.
class MergeChatScreen extends StatefulWidget {
  final Conversation chat;

  const MergeChatScreen({super.key, required this.chat});

  /// What the names of one person mostly share: the first word or, of a phone
  /// number, how it ends.
  static String _core(String name) {
    final digits = name.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) return digits.substring(digits.length - 10);
    return foldText(name).trim().split(RegExp(r'\s+')).first;
  }

  static Set<String> _cores(Conversation chat) => {for (final n in [chat.name, ...chat.parts.map((p) => p.title)]) _core(n)};

  @override
  State<MergeChatScreen> createState() => _MergeChatScreenState();
}

class _MergeChatScreenState extends State<MergeChatScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final query = foldText(_search.text.trim());
    final cores = MergeChatScreen._cores(widget.chat);
    final others = context
        .watch<NotificationProvider>()
        .conversations
        .where((c) => c.key != widget.chat.key && (query.isEmpty || c.isCalled(query)));
    final alike = {for (final c in others) if (MergeChatScreen._cores(c).intersection(cores).isNotEmpty) c};
    final chats = [...alike, ...others.where((c) => !alike.contains(c))];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.chatMergeAction)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.lg),
            child: Text(l10n.chatMergeTitle(widget.chat.name), style: context.text.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: AppSearchField(
              controller: _search,
              hintText: l10n.chatsSearchHint,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: Space.sm),
          Expanded(
            child: chats.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(Space.xxl),
                    child: Text(
                      l10n.chatsNoMatch(_search.text.trim()),
                      textAlign: TextAlign.center,
                      style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(bottom: Space.lg + MediaQuery.paddingOf(context).bottom),
                    itemCount: chats.length,
                    itemBuilder: (context, i) => _choice(chats[i], l10n),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _choice(Conversation chat, AppLocalizations l10n) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.page),
        leading: ChatAvatar(title: chat.name, packageName: chat.packageName, size: 44),
        title: HighlightedText(chat.name, query: _search.text.trim(), maxLines: 1),
        subtitle: Text(
          [context.appLabels(chat.packages), l10n.chatMessageCount(chat.messages.length)].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => Navigator.pop(context, chat),
      );
}
