import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/conversation.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/chat_time.dart';
import '../widgets/app_icon_widget.dart';
import '../widgets/app_search_field.dart';
import '../widgets/chat_avatar.dart';
import '../widgets/shimmer_loading.dart';
import 'conversation_screen.dart';

/// Chats: the archive's messages gathered person by person, like the messaging
/// app they came from - so "what did Mehmet delete?" is two taps, not a scroll
/// through every battery warning of the day.
class ConversationsScreen extends StatefulWidget {
  /// Switches to the Apps tab, for the empty state's "Choose apps".
  final VoidCallback? onChooseApps;

  const ConversationsScreen({super.key, this.onChooseApps});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final _search = TextEditingController();
  String _query = '';
  String? _app;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Conversation c) {
    if (_app != null && c.packageName != _app) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (c.title.toLowerCase().contains(q)) return true;
    return c.messages.any((m) => (m.content ?? '').toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<NotificationProvider>();
    final conversations = Conversation.group(
      provider.allNotifications.where((n) => !provider.isPendingDelete(n.id)),
    );
    // Apps in the order their latest chat arrived.
    final apps = <String>[];
    for (final c in conversations) {
      if (!apps.contains(c.packageName)) apps.add(c.packageName);
    }
    if (_app != null && !apps.contains(_app)) _app = null;
    final visible = conversations.where(_matches).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(l10n.navChats)),
          if (conversations.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.sm),
                child: AppSearchField(
                  controller: _search,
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
          else if (visible.isEmpty)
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
              itemCount: visible.length,
              itemBuilder: (context, i) => _ConversationTile(conversation: visible[i]),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: Space.lg)),
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;

  const _ConversationTile({required this.conversation});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final c = conversation;
    final latest = c.latest;
    final unread = c.unreadCount;
    final locale = Localizations.localeOf(context).toString();
    final time = chatTime(DateTime.fromMillisecondsSinceEpoch(latest.timestamp), DateTime.now(), l10n, locale);
    final app = context.appLabel(c.packageName);
    final preview = _preview(l10n, latest, c.isGroup);

    return Semantics(
      button: true,
      label: [
        c.title,
        app,
        if (unread > 0) l10n.chatUnreadCount(unread),
        if (c.recalledCount > 0) l10n.chatDeletedCount(c.recalledCount),
        preview,
        time,
      ].join(', '),
      excludeSemantics: true,
      onTap: () => ConversationScreen.open(context, c),
      child: InkWell(
        onTap: () => ConversationScreen.open(context, c),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.md),
          child: Row(
            children: [
              ChatAvatar(title: c.title, packageName: c.packageName),
              const SizedBox(width: Space.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleMedium?.copyWith(
                              fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: Space.sm),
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
                        if (latest.isRecalled) ...[
                          Icon(Icons.undo_rounded, size: 16, color: context.tokens.recalled),
                          const SizedBox(width: Space.xs),
                        ] else if (latest.hasImage) ...[
                          Icon(Icons.photo_outlined, size: 16, color: cs.onSurfaceVariant),
                          const SizedBox(width: Space.xs),
                        ],
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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

  static String _preview(AppLocalizations l10n, NotificationModel m, bool group) {
    var text = (m.content ?? '').trim();
    // A kept photo already gets an icon; "📷 Photo" from the chat app would
    // say it twice, and only in the sender's language.
    if (m.hasImage && (text.isEmpty || (text.startsWith('📷') && text.length <= 24))) text = l10n.chatPhoto;
    final sender = m.messagingUser?.trim();
    if (group && sender != null && sender.isNotEmpty) return '$sender: $text';
    return text;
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
