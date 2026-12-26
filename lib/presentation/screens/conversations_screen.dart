import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/conversation.dart';
import '../../domain/text/text_folding.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/chat_time.dart';
import '../util/message_label.dart';
import '../widgets/app_icon_widget.dart';
import '../widgets/app_search_field.dart';
import '../widgets/chat_arrange_sheet.dart';
import '../widgets/chat_avatar.dart';
import '../widgets/highlighted_text.dart';
import '../widgets/mark_read_button.dart';
import '../widgets/shimmer_loading.dart';
import 'conversation_screen.dart';

/// Chats: the archive's messages gathered person by person, like the messaging
/// app they came from - so "what did Mehmet delete?" is two taps, not a scroll
/// through every battery warning of the day.
///
/// A long press on a chat names, pins, merges or hides it. Hidden chats are out
/// of the way, not secret: they can be opened at the end of the list, and a
/// search finds them.
class ConversationsScreen extends StatefulWidget {
  /// Switches to the Apps tab, for the empty state's "Choose apps".
  final VoidCallback? onChooseApps;

  /// Counts up when something outside, such as a shortcut on the app's icon,
  /// asks for the search.
  static final ValueNotifier<int> search = ValueNotifier(0);

  const ConversationsScreen({super.key, this.onChooseApps});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  String _query = '';
  String? _app;
  bool _hiddenShown = false;

  @override
  void initState() {
    super.initState();
    ConversationsScreen.search.addListener(_startSearch);
  }

  void _startSearch() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });

  @override
  void dispose() {
    ConversationsScreen.search.removeListener(_startSearch);
    _searchFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  bool _matches(Conversation c, String query) {
    if (_app != null && !c.packages.contains(_app)) return false;
    return query.isEmpty || c.isCalled(query) || c.latestSaying(query) != null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<NotificationProvider>();
    final conversations = provider.conversations;
    // Apps in the order of their chats.
    final apps = {for (final c in conversations) ...c.packages};
    if (_app != null && !apps.contains(_app)) _app = null;
    final query = foldText(_query.trim());
    final matching = conversations.where((c) => _matches(c, query)).toList();
    final hidden = query.isEmpty ? matching.where((c) => c.isHidden).toList() : const <Conversation>[];
    final visible = [
      ...matching.where((c) => query.isNotEmpty || !c.isHidden),
      if (_hiddenShown) ...hidden,
    ];
    final beforeHidden = _hiddenShown ? visible.length - hidden.length : visible.length;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text(l10n.navChats),
            actions: [
              MarkReadButton(shown: visible.expand((c) => c.messages)),
              const SizedBox(width: Space.sm),
            ],
          ),
          if (conversations.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.sm),
                child: AppSearchField(
                  controller: _search,
                  focusNode: _searchFocus,
                  hintText: l10n.chatsSearchHint,
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            ),
            if (apps.length > 1)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 64,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.sm),
                    children: [
                      ChoiceChip(
                        label: Text(l10n.filterAll),
                        selected: _app == null,
                        onSelected: (_) => setState(() => _app = null),
                      ),
                      for (final pkg in apps) ...[
                        const SizedBox(width: Space.sm),
                        ChoiceChip(
                          avatar: AppIconWidget(packageName: pkg, size: 18),
                          label: Text(context.appLabel(pkg)),
                          selected: _app == pkg,
                          onSelected: (_) => setState(() => _app = _app == pkg ? null : pkg),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
          if (provider.isLoading && conversations.isEmpty)
            const SliverToBoxAdapter(child: ShimmerLoading(itemCount: 6, itemHeight: 72))
          else if (conversations.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyChats(onChooseApps: widget.onChooseApps),
            )
          else if (matching.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(Space.xxl),
                  child: Text(
                    l10n.chatsNoMatch(_query.trim()),
                    textAlign: TextAlign.center,
                    style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: visible.length + (hidden.isEmpty ? 0 : 1),
              itemBuilder: (context, i) => hidden.isNotEmpty && i == beforeHidden
                  ? _HiddenChats(
                      count: hidden.length,
                      isShown: _hiddenShown,
                      onTap: () => setState(() => _hiddenShown = !_hiddenShown),
                    )
                  : _ConversationTile(
                      conversation: visible[hidden.isNotEmpty && i > beforeHidden ? i - 1 : i],
                      search: _query.trim(),
                    ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: Space.lg)),
        ],
      ),
    );
  }
}

/// Opens and closes the hidden chats, at the end of the list.
class _HiddenChats extends StatelessWidget {
  final int count;
  final bool isShown;
  final VoidCallback onTap;

  const _HiddenChats({required this.count, required this.isShown, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        expanded: isShown,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: Space.page),
          leading: const SizedBox(width: 52, child: Icon(Icons.visibility_off_outlined)),
          title: Text(AppLocalizations.of(context)!.chatsHiddenCount(count)),
          trailing: Icon(isShown ? Icons.expand_less_rounded : Icons.expand_more_rounded),
          onTap: onTap,
        ),
      );
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;

  /// What the list was searched for, or empty.
  final String search;

  const _ConversationTile({required this.conversation, required this.search});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final c = conversation;
    // A search shows what it found, and opens the chat there, rather than what
    // was said last.
    final query = foldText(search);
    final found = query.isEmpty ? null : c.latestSaying(query);
    final shown = found ?? c.latest;
    final unread = c.unreadCount;
    final locale = Localizations.localeOf(context).toString();
    final time = chatTime(DateTime.fromMillisecondsSinceEpoch(shown.timestamp), DateTime.now(), l10n, locale);
    final sender = c.senderOf(shown);
    final message = messagePreview(shown, l10n);
    final line = shown.isOwn
        ? l10n.chatYou(message)
        : sender != null
            ? '$sender: $message'
            : message;
    final before = shown.earlierTextSaying(query);
    final preview = before == null ? excerptAround(line, query) : '${l10n.editedBefore}: ${excerptAround(before, query)}';
    void open() => ConversationScreen.open(context, c, messageId: found?.id, query: found == null ? '' : search);
    void arrange() => ChatArrangeSheet.show(context, c);

    return Semantics(
      button: true,
      label: [
        c.name,
        context.appLabels(c.packages),
        if (c.isPinned) l10n.chatPinned,
        if (unread > 0) l10n.chatUnreadCount(unread),
        if (c.recalledCount > 0) l10n.chatDeletedCount(c.recalledCount),
        preview,
        time,
      ].join(', '),
      excludeSemantics: true,
      onTap: open,
      onLongPress: arrange,
      onLongPressHint: l10n.chatArrangeAction,
      child: InkWell(
        onTap: open,
        onLongPress: arrange,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.md),
          child: Row(
            children: [
              ChatAvatar(title: c.name, packageName: c.packageName),
              const SizedBox(width: Space.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: HighlightedText(
                            c.name,
                            query: search,
                            maxLines: 1,
                            style: context.text.titleMedium?.copyWith(
                              fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: Space.sm),
                        if (c.isPinned) ...[
                          Icon(Icons.push_pin_rounded, size: 16, color: cs.onSurfaceVariant),
                          const SizedBox(width: Space.xs),
                        ],
                        Text(
                          time,
                          style: context.text.labelMedium?.copyWith(
                            color: unread > 0 ? cs.primary : cs.onSurfaceVariant,
                            fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.xs),
                    Row(
                      children: [
                        if (shown.isRecalled) ...[
                          Icon(Icons.undo_rounded, size: 16, color: context.tokens.recalled),
                          const SizedBox(width: Space.xs),
                        ] else if (shown.hasImage) ...[
                          Icon(
                            shown.isVideo ? Icons.videocam_outlined : Icons.photo_outlined,
                            size: 16,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: Space.xs),
                        ],
                        Expanded(
                          child: HighlightedText(
                            preview,
                            query: search,
                            maxLines: 1,
                            style: context.text.bodyMedium?.copyWith(
                              color: unread > 0 ? cs.onSurface : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (c.recalledCount > 0) ...[
                          const SizedBox(width: Space.sm),
                          _Badge(
                            label: l10n.chatDeletedCount(c.recalledCount),
                            background: context.tokens.recalledContainer,
                            foreground: context.tokens.onRecalledContainer,
                          ),
                        ],
                        if (unread > 0) ...[
                          const SizedBox(width: Space.sm),
                          _Badge(label: '$unread', background: cs.primary, foreground: cs.onPrimary, round: true),
                        ],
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

class _Badge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final bool round;

  const _Badge({required this.label, required this.background, required this.foreground, this.round = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(round ? 11 : Radii.sm)),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: context.text.labelMedium?.copyWith(color: foreground, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _EmptyChats extends StatelessWidget {
  final VoidCallback? onChooseApps;

  const _EmptyChats({this.onChooseApps});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    return Padding(
      padding: const EdgeInsets.all(Space.xxl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(color: cs.secondaryContainer, shape: BoxShape.circle),
            child: Icon(Icons.forum_outlined, size: 40, color: cs.onSecondaryContainer),
          ),
          const SizedBox(height: Space.xl),
          Text(l10n.chatsEmptyTitle, style: context.text.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: Space.sm),
          Text(
            l10n.chatsEmptyBody,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium?.copyWith(color: cs.onSurfaceVariant, height: 1.5),
          ),
          if (onChooseApps != null) ...[
            const SizedBox(height: Space.xl),
            FilledButton.tonalIcon(
              onPressed: onChooseApps,
              icon: const Icon(Icons.apps_rounded),
              label: Text(l10n.chatsChooseApps),
            ),
          ],
        ],
      ),
    );
  }
}
