import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../domain/models/conversation.dart';
import '../../domain/models/notification_model.dart';
import '../../domain/text/message_text.dart';
import '../../domain/text/text_folding.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/chat_time.dart';
import '../util/message_label.dart';
import '../widgets/app_search_field.dart';
import '../widgets/chat_avatar.dart';
import '../widgets/chat_menu.dart';
import '../widgets/code_chip.dart';
import '../widgets/highlighted_text.dart';
import '../widgets/kept_picture.dart';
import '../widgets/notification_detail_sheet.dart';

/// One conversation read like a chat: bubbles oldest to newest, a label between
/// days, photos inline, and a message its sender deleted marked as such - the
/// moment this app exists for.
///
/// It reads the archive live, so starring or deleting a message from its
/// details shows up here at once. Whatever it shows is marked read, also a
/// message that arrives while it is open.
///
/// It can be searched, and opened at one message: what a search found, or what
/// an alert was about, is shown where it was said, between what came before it
/// and after.
class ConversationScreen extends StatefulWidget {
  final String packageName;
  final String title;

  /// The message to open the chat at; null for the latest one.
  final int? messageId;

  /// What the chat list was searched for: the search in here starts with it.
  final String query;

  const ConversationScreen({
    super.key,
    required this.packageName,
    required this.title,
    this.messageId,
    this.query = '',
  });

  static Future<void> open(BuildContext context, Conversation conversation, {int? messageId, String query = ''}) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationScreen(
          packageName: conversation.packageName,
          title: conversation.title,
          messageId: messageId,
          query: query,
        ),
      ),
    );
  }

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

/// The message a chat is opened at. A new one for every opening, so that the
/// list starts afresh at it each time.
class _Target {
  final int messageId;
  final GlobalKey bubble = GlobalKey();

  _Target(this.messageId);
}

class _ConversationScreenState extends State<ConversationScreen> {
  /// How long the message the chat was opened at stays tinted.
  static const _tintFor = Duration(seconds: 3);

  /// No row of the list is lower than this.
  static const double _lowestRow = 40;

  final _scroll = ScrollController();
  late final _search = TextEditingController(text: widget.query);
  bool _searching = false;

  _Target? _target;
  bool _tinted = false;
  Timer? _tint;

  @override
  void initState() {
    super.initState();
    if (widget.messageId case final int id) _goTo(id);
  }

  @override
  void dispose() {
    _tint?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _openSearch() {
    // What was searched for before is there again, ready to be typed over.
    _search.selection = TextSelection(baseOffset: 0, extentOffset: _search.text.length);
    setState(() => _searching = true);
  }

  void _closeSearch() => setState(() => _searching = false);

  /// Opens the chat at a message, tinted for a moment so that it is found at a
  /// glance.
  void _goTo(int messageId) {
    _searching = false;
    _target = _Target(messageId);
    _tinted = true;
    _tint?.cancel();
    _tint = Timer(_tintFor, () => setState(() => _tinted = false));
    _center(_target!);
  }

  /// Brings the message to the middle of the screen once it is laid out.
  void _center(_Target target, {int tries = 20}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || target != _target || !_scroll.hasClients) return;
      final bubble = target.bubble.currentContext;
      if (bubble != null) {
        Scrollable.ensureVisible(bubble, alignment: 0.5);
        return;
      }
      final chat = _find(context.read<NotificationProvider>());
      if (chat == null || !chat.messages.any((m) => m.id == target.messageId)) return; // Deleted since.
      // Not laid out yet, so it is further up (see _list).
      final position = _scroll.position;
      if (tries == 0 || position.pixels >= position.maxScrollExtent) return;
      position.jumpTo(math.min(position.pixels + position.viewportDimension, position.maxScrollExtent));
      _center(target, tries: tries - 1);
    });
  }

  Conversation? _find(NotificationProvider provider) {
    final key = Conversation.keyFor(widget.packageName, widget.title);
    return provider.conversations.where((c) => c.key == key).firstOrNull;
  }

  void _markRead(NotificationProvider provider, List<NotificationModel> messages) {
    // Nobody has seen what arrives behind the vault's lock or another screen.
    if (!TickerMode.valuesOf(context).enabled) return;
    final unread = [for (final m in messages) if (!m.isRead) m.id];
    if (unread.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) provider.setRead(unread, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final chat = _find(provider);
    final messages = chat?.messages ?? const <NotificationModel>[];
    _markRead(provider, messages);
    final searching = _searching && chat != null;
    final query = searching ? foldText(_search.text.trim()) : '';

    return PopScope(
      // Back leaves the search first, then the chat.
      canPop: !searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSearch();
      },
      child: Scaffold(
        appBar: searching ? _searchBar() : _titleBar(chat),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Stays where it was under what a search finds, but lends no photo
            // to it: the same photo may be in both.
            Visibility(
              visible: query.isEmpty,
              maintainState: true,
              child: HeroMode(
                enabled: query.isEmpty,
                child: chat == null ? const SizedBox.shrink() : _list(chat, messages, target: _target),
              ),
            ),
            if (searching && query.isNotEmpty) _found(chat, query),
          ],
        ),
      ),
    );
  }

  AppBar _titleBar(Conversation? chat) {
    final l10n = AppLocalizations.of(context)!;
    return AppBar(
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
                  '${context.appLabel(widget.packageName)} · ${l10n.chatMessageCount(chat?.messages.length ?? 0)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: chat == null
          ? null
          : [
              IconButton(
                tooltip: l10n.chatSearchAction,
                icon: const Icon(Icons.search_rounded),
                onPressed: _openSearch,
              ),
              ChatMenu(chat: chat),
            ],
    );
  }

  AppBar _searchBar() {
    final l10n = AppLocalizations.of(context)!;
    return AppBar(
      toolbarHeight: 72,
      titleSpacing: 0,
      // Closes the search, where the chat's own arrow leaves the chat.
      leading: IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: const BackButtonIcon(),
        onPressed: _closeSearch,
      ),
      title: Padding(
        padding: const EdgeInsets.only(right: Space.page),
        child: AppSearchField(
          controller: _search,
          autofocus: true,
          hintText: l10n.chatSearchAction,
          onChanged: (_) => setState(() {}),
        ),
      ),
    );
  }

  /// What the search found. Tapping a message shows it in the chat, between
  /// what came before it and after.
  Widget _found(Conversation chat, String query) {
    final l10n = AppLocalizations.of(context)!;
    final found = chat.saying(query).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.xs),
            child: Text(
              found.isEmpty ? l10n.chatSearchNone(_search.text.trim()) : l10n.chatSearchCount(found.length),
              textAlign: TextAlign.center,
              style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ),
        ),
        Expanded(child: _list(chat, found, query: query)),
      ],
    );
  }

  /// [messages] of [chat] from the bottom up, the way a chat reads.
  ///
  /// With a [target] the list starts from that message and reaches both ways,
  /// so one far back in a long chat is there at once, without everything after
  /// it being laid out first.
  Widget _list(Conversation chat, List<NotificationModel> messages, {_Target? target, String query = ''}) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final now = DateTime.now();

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

    Widget row(int i) {
      final item = items[i];
      if (item is String) return _DaySeparator(label: item);
      final m = item as NotificationModel;
      // In a group, name the sender when the speaker changes - and always in
      // what a search found, where the messages around it are missing.
      final next = i + 1 < items.length && items[i + 1] is NotificationModel ? items[i + 1] as NotificationModel : null;
      final sender = chat.senderOf(m);
      final sameAsBefore = query.isEmpty && next != null && chat.senderOf(next) == sender;
      final isTarget = target?.messageId == m.id;
      return _Bubble(
        key: isTarget ? target!.bubble : null,
        message: m,
        sender: sameAsBefore ? null : sender,
        tinted: isTarget && _tinted,
        query: query,
        onTap: query.isEmpty
            ? () => NotificationDetailSheet.show(context, m, inChat: true)
            : () => setState(() => _goTo(m.id)),
      );
    }

    // Rows from the start on are laid out upwards from the bottom of the screen,
    // the ones before it downwards, out of sight. There has to be a screen full
    // of rows above it, or the beginning of the chat would open on empty space.
    final screenful = (MediaQuery.sizeOf(context).height / _lowestRow).ceil();
    final at = target == null ? 0 : items.indexWhere((i) => i is NotificationModel && i.id == target.messageId);
    final start = math.max(0, math.min(at, items.length - screenful));

    // Clear of the gesture bar: Android draws apps edge to edge.
    final bottom = Space.lg + MediaQuery.paddingOf(context).bottom;
    const fromStart = ValueKey('from start');
    return CustomScrollView(
      key: ObjectKey(target),
      controller: query.isEmpty ? _scroll : null,
      reverse: true,
      center: fromStart,
      slivers: [
        if (start > 0)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(Space.md, 0, Space.md, bottom),
            sliver: SliverList.builder(itemCount: start, itemBuilder: (_, i) => row(start - 1 - i)),
          ),
        SliverPadding(
          key: fromStart,
          padding: EdgeInsets.fromLTRB(Space.md, Space.md, Space.md, start > 0 ? 0 : bottom),
          sliver: SliverList.builder(itemCount: items.length - start, itemBuilder: (_, i) => row(start + i)),
        ),
      ],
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

  /// Who wrote it, where that has to be said.
  final String? sender;

  /// The message the chat was opened at stands out for a moment.
  final bool tinted;

  /// What was searched for, to mark where the message says it.
  final String query;
  final VoidCallback onTap;

  const _Bubble({
    super.key,
    required this.message,
    required this.sender,
    required this.tinted,
    required this.query,
    required this.onTap,
  });

  /// Up to this many emoji on their own are drawn large, as chat apps do.
  static const int _maxLargeEmoji = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final tokens = context.tokens;
    final m = message;
    final locale = Localizations.localeOf(context).toString();
    final time = DateFormat.Hm(locale).format(DateTime.fromMillisecondsSinceEpoch(m.timestamp));
    final text = messageBody(m, l10n);
    final emoji = m.hasImage ? 0 : emojiOnlyLength(text);
    final largeEmoji = emoji > 0 && emoji <= _maxLargeEmoji;
    // Large emoji and stickers stand on their own, without a bubble behind them.
    final bare = largeEmoji || m.hasSeeThroughImage && text.isEmpty;
    final sender = this.sender;
    final code = m.codeToCopy;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.8;
    // What the owner answered stands on the other side, as in every chat app.
    final surface = m.isOwn ? cs.secondaryContainer : cs.surfaceContainerHigh;
    final ink = m.isOwn && !bare ? cs.onSecondaryContainer : null;
    final muted = ink ?? cs.onSurfaceVariant;
    final plain = bare ? Colors.transparent : surface;
    final tint = Color.alphaBlend(cs.primary.withValues(alpha: 0.24), surface);
    // Found in what it said before it was edited: then that has to be seen.
    final before = m.earlierTextSaying(foldText(query));
    const corner = Radius.circular(Radii.lg);
    const tail = Radius.circular(6);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Align(
        alignment: m.isOwn ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: tinted ? tint : plain),
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 400),
            builder: (context, color, bubble) => Material(
              color: color,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.only(
                  topLeft: corner,
                  topRight: corner,
                  bottomRight: m.isOwn ? tail : corner,
                  bottomLeft: m.isOwn ? corner : tail,
                ),
                side: m.isRecalled ? BorderSide(color: tokens.recalled, width: 1.5) : BorderSide.none,
              ),
              clipBehavior: Clip.antiAlias,
              child: bubble,
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, Space.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (sender != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: HighlightedText(
                          sender,
                          query: query,
                          style: context.text.labelLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w700),
                        ),
                      ),
                    if (m.hasImage)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.xs, bottom: Space.xs),
                        child: KeptPictureButton(
                          picture: KeptPicture(
                            notification: m,
                            width: 240,
                            height: m.hasSeeThroughImage ? 160 : 180,
                          ),
                        ),
                      ),
                    if (before != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Space.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.editedBefore, style: context.text.labelMedium?.copyWith(color: muted)),
                            HighlightedText(
                              before,
                              query: query,
                              style: context.text.bodyLarge?.copyWith(color: muted),
                            ),
                          ],
                        ),
                      ),
                    if (text.isNotEmpty)
                      HighlightedText(
                        text,
                        query: query,
                        style: largeEmoji
                            ? const TextStyle(fontSize: 36, height: 1.25)
                            : context.text.bodyLarge?.copyWith(color: ink),
                      ),
                    if (code != null)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.sm),
                        child: CodeChip(code: code),
                      ),
                    const SizedBox(height: Space.xs),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: Space.xs,
                      children: [
                        if (m.isRecalled) ...[
                          Icon(Icons.undo_rounded, size: 16, color: tokens.recalled),
                          Text(
                            deletedLabel(m, l10n),
                            style: context.text.labelMedium?.copyWith(color: tokens.recalled, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: Space.xs),
                        ],
                        // A tap on the bubble shows what it said.
                        if (m.isEdited) ...[
                          Icon(Icons.edit_rounded, size: 16, color: muted),
                          Text(
                            l10n.chatEdited,
                            style: context.text.labelMedium?.copyWith(color: muted, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: Space.xs),
                        ],
                        if (m.isStarred) Icon(Icons.star_rounded, size: 16, color: ink ?? cs.primary),
                        Text(
                          time,
                          style: context.text.labelMedium?.copyWith(color: muted),
                          // Which side it is on says nothing to a screen reader.
                          semanticsLabel: m.isOwn ? l10n.chatOwnTime(time) : null,
                        ),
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
