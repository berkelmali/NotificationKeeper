import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import '../widgets/kept_file_tile.dart';
import '../widgets/kept_picture.dart';
import '../widgets/missing_media_hint.dart';
import '../widgets/notification_detail_sheet.dart';
import '../widgets/reply_bar.dart';

/// One conversation read like a chat: bubbles oldest to newest, a label between
/// days, photos inline, and a message its sender deleted marked as such - the
/// moment this app exists for.
///
/// It reads the archive live, so starring or deleting a message from its
/// details shows up here at once. A message that has been on the screen is
/// marked read, and all before it; one further down is not. Who reads further
/// up keeps their place when a message arrives, with a button that leads down
/// to it.
///
/// It can be searched, and opened at one message: what a search found, or what
/// an alert was about, is shown where it was said, between what came before it
/// and after. What was deleted, and what has a link in it, can be seen on its
/// own ([ChatExcerpt]).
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

  static Route<void> route(Conversation conversation, {int? messageId, String query = ''}) => MaterialPageRoute<void>(
        builder: (_) => ConversationScreen(
          packageName: conversation.packageName,
          title: conversation.title,
          messageId: messageId,
          query: query,
        ),
      );

  static Future<void> open(BuildContext context, Conversation conversation, {int? messageId, String query = ''}) =>
      Navigator.of(context).push(route(conversation, messageId: messageId, query: query));

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

/// The message a chat is opened at.
class _Target {
  final int messageId;
  final GlobalKey bubble = GlobalKey();
  bool isFound = false;

  _Target(this.messageId);
}

/// Where a message stands in its chat, also once it is deleted: when it was
/// sent and, among messages of the same moment, the order they came in.
typedef _Place = ({int time, int id});

extension on NotificationModel {
  _Place get place => (time: timestamp, id: id);

  bool isAfter(_Place place) => timestamp > place.time || timestamp == place.time && id > place.id;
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

  /// What is shown of the chat instead of all of it.
  ChatExcerpt? _excerpt;
  bool _tinted = false;
  Timer? _tint;

  /// Where the list starts: at the message in this place or, once that is
  /// deleted, the one before it. Null for the end of the chat. What is above it
  /// fills the screen (see _list).
  _Place? _start;

  /// Changes when the list has to start afresh, from [_start].
  Object _listKey = Object();

  /// The list that was drawn last, and whether it had rows below its start.
  Object? _drawn;
  bool _hadBelow = false;

  /// The latest message the chat had when it was last drawn.
  _Place? _latest;

  /// The latest message that has been on the screen.
  _Place? _seen;

  /// Nothing lies over the chat: no lock, no photo, no details.
  bool _inFront = false;
  bool _marking = false;

  /// The list starts afresh, but not where the reader is. It is only drawn once
  /// it is there: what is drawn counts as seen.
  bool _isMoving = false;

  /// Whether there is more of the chat below the screen.
  final _more = ValueNotifier(false);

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
    _more.dispose();
    super.dispose();
  }

  void _openSearch() {
    // What was searched for before is there again, ready to be typed over.
    _search.selection = TextSelection(baseOffset: 0, extentOffset: _search.text.length);
    setState(() => _searching = true);
  }

  void _showWhole() => setState(() {
        _searching = false;
        _excerpt = null;
      });

  /// Opens the chat at a message, tinted for a moment so that it is found at a
  /// glance.
  void _goTo(int messageId) {
    _searching = false;
    _excerpt = null;
    _startAt(null);
    _target = _Target(messageId);
    _tinted = true;
    _tint?.cancel();
    _tint = Timer(_tintFor, () => setState(() => _tinted = false));
  }

  void _startAt(_Place? place) {
    _target = null;
    _start = place;
    _listKey = Object();
  }

  bool get _isAtEnd {
    if (!_scroll.hasClients) return true;
    final position = _scroll.position;
    return !position.hasContentDimensions || position.extentBefore < 1;
  }

  /// Settles where the list starts, now that the chat holds [messages].
  void _settle(List<NotificationModel> messages) {
    final latest = messages.lastOrNull;
    final target = _target;
    final wanted = target == null || target.isFound
        ? null
        : messages.where((m) => m.id == target.messageId).firstOrNull;
    if (wanted != null) {
      target!.isFound = true;
      _start = wanted.place;
      _listKey = Object();
      _center(target);
    } else if (!_isAtEnd) {
      // What arrives from here on goes below the screen and moves nothing.
      _start ??= _latest;
    } else if (_start != null && _latest != null && (latest?.isAfter(_latest!) ?? false)) {
      // At the end of the chat, what arrives is there to be seen.
      _startAt(null);
    }
    _latest = latest?.place;
  }

  /// Brings the message to the middle of the screen once it is laid out.
  void _center(_Target target, {int tries = 20}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || target != _target || !_scroll.hasClients) return;
      final bubble = target.bubble.currentContext;
      final position = _scroll.position;
      if (bubble != null) {
        // One taller than the screen is read from its top. The list is upside
        // down, so that is its end.
        final isTall = bubble.size!.height > position.viewportDimension;
        Scrollable.ensureVisible(bubble, alignment: isTall ? 1 : 0.5);
        return;
      }
      final chat = context.read<NotificationProvider>().chatCalled(widget.packageName, widget.title);
      if (chat == null || !chat.messages.any((m) => m.id == target.messageId)) return; // Deleted since.
      // Not laid out yet, so it is further up (see _list).
      if (tries == 0 || position.pixels >= position.maxScrollExtent) return;
      position.jumpTo(math.min(position.pixels + position.viewportDimension, position.maxScrollExtent));
      _center(target, tries: tries - 1);
    });
  }

  /// Starts the list further down when what is above its start no longer fills
  /// the screen. The reader was up there, so that is where they stay.
  void _refill() {
    if (!mounted || !_scroll.hasClients || _scroll.position.maxScrollExtent > 0) return;
    setState(() {
      _listKey = Object();
      _isMoving = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      setState(() => _isMoving = false);
    });
  }

  void _onSeen(NotificationModel message) {
    if (_seen != null && !message.isAfter(_seen!)) return;
    _seen = message.place;
    _markRead();
  }

  /// Marks what has been on the screen read, and all before it. Nobody has seen
  /// what is further down, or came in under the vault's lock or a photo.
  void _markRead() {
    if (_marking) return;
    _marking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _marking = false;
      final seen = _seen;
      if (!mounted || !_inFront || seen == null) return;
      final provider = context.read<NotificationProvider>();
      final messages =
          provider.chatCalled(widget.packageName, widget.title)?.messages ?? const <NotificationModel>[];
      provider.setRead([for (final m in messages) if (!m.isRead && !m.isAfter(seen)) m.id], true);
    });
  }

  bool _onScrolled(ScrollMetrics metrics) {
    _more.value = metrics.extentBefore > _lowestRow;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final chat = provider.chatCalled(widget.packageName, widget.title);
    final messages = chat?.messages ?? const <NotificationModel>[];
    _settle(messages);
    _inFront = TickerMode.valuesOf(context).enabled && (ModalRoute.isCurrentOf(context) ?? true);
    _markRead();
    final searching = _searching && chat != null;
    final query = searching ? foldText(_search.text.trim()) : '';
    final excerpt = chat == null ? null : _excerpt;
    final isWhole = query.isEmpty && excerpt == null;

    return PopScope(
      // Back leaves the search or the excerpt first, then the chat.
      canPop: !searching && excerpt == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _showWhole();
      },
      child: Scaffold(
        appBar: searching
            ? _searchBar()
            : excerpt != null
                ? _excerptBar(chat!, excerpt)
                : _titleBar(chat),
        bottomNavigationBar: switch (chat?.messages.where((n) => !n.isOwn).lastOrNull) {
          final latest? when isWhole => Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: ReplyBar(message: latest),
            ),
          _ => null,
        },
        body: Column(
          children: [
            if (isWhole) MissingMediaHint(packageName: widget.packageName, messages: messages),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Stays where it was under what a search finds, but lends no photo
                  // to it: the same photo may be in both.
                  Visibility(
                    visible: isWhole,
                    maintainState: true,
                    child: HeroMode(
                      enabled: isWhole,
                      child: chat == null ? const SizedBox.shrink() : _whole(chat),
                    ),
                  ),
                  if (searching && query.isNotEmpty) _found(chat, query),
                  if (excerpt != null) _list(chat!, chat.messages.where(excerpt.has).toList()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  AppBar _titleBar(Conversation? chat) {
    final l10n = AppLocalizations.of(context)!;
    final name = chat?.name ?? widget.title;
    return AppBar(
      titleSpacing: 0,
      title: Row(
        children: [
          ChatAvatar(title: name, packageName: widget.packageName, size: 40),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
                Text(
                  [
                    context.appLabels(chat?.packages ?? [widget.packageName]),
                    l10n.chatMessageCount(chat?.messages.length ?? 0),
                  ].join(' · '),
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
              ChatMenu(chat: chat, onExcerpt: (excerpt) => setState(() => _excerpt = excerpt)),
            ],
    );
  }

  AppBar _excerptBar(Conversation chat, ChatExcerpt excerpt) {
    final l10n = AppLocalizations.of(context)!;
    return AppBar(
      titleSpacing: 0,
      leading: _wholeButton(),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(excerpt.label(l10n), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
          Text(
            chat.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  /// Leads back to the whole chat, where the chat's own arrow leaves it.
  Widget _wholeButton() => IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: const BackButtonIcon(),
        onPressed: _showWhole,
      );

  AppBar _searchBar() {
    final l10n = AppLocalizations.of(context)!;
    return AppBar(
      toolbarHeight: 72,
      titleSpacing: 0,
      leading: _wholeButton(),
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

  /// The chat itself, with a button that leads to its end from further up.
  Widget _whole(Conversation chat) => Stack(
        fit: StackFit.expand,
        children: [
          NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => _onScrolled(n.metrics),
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) => _onScrolled(n.metrics),
              child: Offstage(offstage: _isMoving, child: _list(chat, chat.messages, isWhole: true)),
            ),
          ),
          PositionedDirectional(
            end: Space.lg,
            bottom: Space.lg + MediaQuery.paddingOf(context).bottom,
            child: _ToLatest(
              shown: _more,
              unread: chat.unreadCount,
              onPressed: () => setState(() => _startAt(null)),
            ),
          ),
        ],
      );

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

  /// [messages] of [chat] from the bottom up, the way a chat reads. A tap on one
  /// opens its details or, when they are not the [isWhole] chat, shows it there.
  ///
  /// The list starts from the message at [_start] and reaches both ways, so one
  /// far back in a long chat is there at once, without everything after it being
  /// laid out first.
  Widget _list(Conversation chat, List<NotificationModel> messages, {bool isWhole = false, String query = ''}) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final now = DateTime.now();
    final target = isWhole ? _target : null;
    final hasSeveralApps = chat.packages.length > 1;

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
      // In a group, name the sender when the speaker changes - and always
      // where the messages around it are missing.
      final next = i + 1 < items.length && items[i + 1] is NotificationModel ? items[i + 1] as NotificationModel : null;
      final sender = chat.senderOf(m);
      final sameAsBefore = isWhole && next != null && chat.senderOf(next) == sender;
      final isTarget = target?.messageId == m.id;
      final bubble = _Bubble(
        key: isTarget ? target!.bubble : null,
        message: m,
        sender: sameAsBefore ? null : sender,
        app: hasSeveralApps ? context.appLabel(m.packageName) : null,
        tinted: isTarget && _tinted,
        query: query,
        opensDetails: isWhole,
        onTap: isWhole
            ? () => NotificationDetailSheet.show(context, m, inChat: true)
            : () => setState(() => _goTo(m.id)),
      );
      return isWhole ? _Seen(messageId: m.id, onSeen: () => _onSeen(m), child: bubble) : bubble;
    }

    // Rows from the start on are laid out upwards from the bottom of the screen,
    // the ones before it downwards, out of sight. There has to be a screen full
    // of rows above it, or the beginning of the chat would open on empty space.
    final screenful = (MediaQuery.sizeOf(context).height / _lowestRow).ceil();
    final from = isWhole ? _start : null;
    final at = from == null ? 0 : items.indexWhere((i) => i is NotificationModel && !i.isAfter(from));
    var start = at < 0 ? items.length : at;
    if (isWhole && _drawn != _listKey) {
      start = math.max(0, math.min(start, items.length - screenful));
      if (start > 0 && items[start] is String) start--;
      // It stays at this row, whatever comes in below.
      _start = start > 0 ? (items[start] as NotificationModel).place : null;
    } else if (isWhole && start > 0 && items.length - start < screenful) {
      // Fewer rows can fill the screen too, until some of them are deleted.
      WidgetsBinding.instance.addPostFrameCallback((_) => _refill());
    }

    // Clear of the gesture bar: Android draws apps edge to edge.
    final bottom = Space.lg + MediaQuery.paddingOf(context).bottom;
    if (isWhole) {
      // That space is under the latest message. When one arrives below the
      // screen it moves down there, and nothing on the screen may move with it.
      if (_drawn == _listKey && _hadBelow != start > 0 && _scroll.hasClients) {
        _scroll.position.correctBy(_hadBelow ? bottom : -bottom);
      }
      _drawn = _listKey;
      _hadBelow = start > 0;
    }
    const fromStart = ValueKey('from start');
    return CustomScrollView(
      key: isWhole ? ObjectKey(_listKey) : null,
      controller: isWhole ? _scroll : null,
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

/// Leads to the end of the chat, and says how much there is unread. Only there
/// while the end is out of sight.
class _ToLatest extends StatelessWidget {
  final ValueListenable<bool> shown;
  final int unread;
  final VoidCallback onPressed;

  const _ToLatest({required this.shown, required this.unread, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    return ValueListenableBuilder(
      valueListenable: shown,
      builder: (context, shown, button) => shown ? button! : const SizedBox.shrink(),
      child: Badge(
        isLabelVisible: unread > 0,
        backgroundColor: cs.primary,
        textColor: cs.onPrimary,
        // Said by the button.
        label: ExcludeSemantics(child: Text(unread > 999 ? '999+' : '$unread')),
        child: FloatingActionButton.small(
          heroTag: null,
          tooltip: [l10n.chatToLatest, if (unread > 0) l10n.chatUnreadCount(unread)].join(', '),
          backgroundColor: cs.surfaceContainerHighest,
          foregroundColor: cs.onSurface,
          onPressed: onPressed,
          child: const Icon(Icons.keyboard_arrow_down_rounded),
        ),
      ),
    );
  }
}

/// Tells when [child] is drawn. A list also builds the rows that are about to
/// come into sight, but only draws the ones that are.
class _Seen extends SingleChildRenderObjectWidget {
  final int messageId;
  final VoidCallback onSeen;

  const _Seen({required this.messageId, required this.onSeen, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSeen(messageId, onSeen);

  @override
  void updateRenderObject(BuildContext context, _RenderSeen renderObject) => renderObject
    ..onSeen = onSeen
    ..messageId = messageId;
}

class _RenderSeen extends RenderProxyBox {
  int _messageId;
  VoidCallback onSeen;

  _RenderSeen(this._messageId, this.onSeen);

  /// A row is used again for the next message. When that one looks just the
  /// same, nothing else would have it drawn.
  set messageId(int value) {
    if (value == _messageId) return;
    _messageId = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    onSeen();
    super.paint(context, offset);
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

  /// Where it was written, in a chat that has messages from several apps.
  final String? app;

  /// The message the chat was opened at stands out for a moment.
  final bool tinted;

  /// A tap opens its details, rather than its place in the chat.
  final bool opensDetails;

  /// What was searched for, to mark where the message says it.
  final String query;
  final VoidCallback onTap;

  const _Bubble({
    super.key,
    required this.message,
    required this.sender,
    required this.app,
    required this.tinted,
    required this.opensDetails,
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
                    if (m.hasFile && !(m.isVideo && m.hasImage))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: Space.xs),
                        child: KeptFileTile(notification: m),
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
                        if (m.isEdited) ...[
                          Icon(Icons.edit_rounded, size: 16, color: muted),
                          Text(
                            // The details have what it said before.
                            opensDetails ? l10n.chatEdited : l10n.editedBadge,
                            style: context.text.labelMedium?.copyWith(color: muted, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: Space.xs),
                        ],
                        if (m.isStarred) Icon(Icons.star_rounded, size: 16, color: ink ?? cs.primary),
                        if (m.sourceDevice case final device?) ...[
                          Icon(Icons.phonelink_rounded, size: 16, color: muted),
                          Text(
                            '$device ·',
                            semanticsLabel: l10n.fromDevice(device),
                            style: context.text.labelMedium?.copyWith(color: muted),
                          ),
                        ],
                        if (app != null) Text('$app ·', style: context.text.labelMedium?.copyWith(color: muted)),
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
