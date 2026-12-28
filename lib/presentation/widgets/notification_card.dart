import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../theme/app_tokens.dart';
import '../util/reminder.dart';
import 'app_icon_widget.dart';
import 'kept_file_tile.dart';
import 'kept_picture.dart';

/// One notification in the archive, as a list row: the app's icon, the title
/// and time on one line, two lines of text, then the app's name and what is
/// special about it - deleted by its sender, a code, a tag - each said in
/// words, never by colour alone. Unread rows are bold with a dot. Swipe left
/// to delete (with undo), right to star.
class NotificationCard extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDismissed;

  /// A swipe to the right.
  final VoidCallback? onStarred;
  final bool picked;
  final int index;

  const NotificationCard({
    super.key,
    required this.notification,
    this.onTap,
    this.onLongPress,
    this.onDismissed,
    this.onStarred,
    this.picked = false,
    this.index = 0,
  });

  static String relativeTime(AppLocalizations l10n, String locale, DateTime date, DateTime now) {
    final diff = now.difference(date);
    if (diff.inMinutes < 1) return l10n.justNow;
    if (diff.inMinutes < 60) return l10n.minutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return l10n.hoursAgo(diff.inHours);
    if (diff.inDays < 7) return l10n.daysAgo(diff.inDays);
    return DateFormat.MMMd(locale).format(date);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final tokens = context.tokens;
    final n = notification;
    final unread = !n.isRead;
    final locale = Localizations.localeOf(context).toString();
    final time = relativeTime(l10n, locale, DateTime.fromMillisecondsSinceEpoch(n.timestamp), DateTime.now());
    final appName = context.appLabel(n.packageName);
    final code = n.codeToCopy;
    final text = (n.content ?? '').trim();

    final badges = <Widget>[
      if (n.sourceDevice case final device?)
        _Badge(
          icon: Icons.phonelink_rounded,
          label: device,
          spoken: l10n.fromDevice(device),
          background: cs.primaryContainer,
          foreground: cs.onPrimaryContainer,
        ),
      if (n.isRecalled)
        _Badge(
          icon: Icons.undo_rounded,
          label: l10n.recalledBadge,
          background: tokens.recalledContainer,
          foreground: tokens.onRecalledContainer,
        ),
      if (n.isEdited)
        _Badge(
          icon: Icons.edit_rounded,
          label: l10n.editedBadge,
          background: cs.surfaceContainerHighest,
          foreground: cs.onSurfaceVariant,
        ),
      if (code != null)
        _Badge(
          icon: Icons.key_rounded,
          label: code,
          background: cs.secondaryContainer,
          foreground: cs.onSecondaryContainer,
          tabular: true,
        ),
      if (n.codeShredded)
        _Badge(
          icon: Icons.local_fire_department_rounded,
          label: l10n.codeShreddedLabel,
          background: cs.surfaceContainerHighest,
          foreground: cs.onSurfaceVariant,
        ),
      if (n.remindAt case final at?)
        _Badge(
          icon: Icons.alarm_rounded,
          label: reminderLabel(DateTime.fromMillisecondsSinceEpoch(at), locale),
          background: cs.primaryContainer,
          foreground: cs.onPrimaryContainer,
        ),
      if (n.tagList.isNotEmpty)
        _Badge(
          icon: Icons.label_outline_rounded,
          label: n.tagList.length > 1 ? '${n.tagList.first} +${n.tagList.length - 1}' : n.tagList.first,
          background: cs.tertiaryContainer,
          foreground: cs.onTertiaryContainer,
        ),
    ];

    Widget row = MergeSemantics(
      child: Material(
        type: picked ? MaterialType.canvas : MaterialType.transparency,
        color: picked ? cs.secondaryContainer.withValues(alpha: 0.6) : null,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (picked)
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: cs.primary,
                    child: Icon(Icons.check_rounded, color: cs.onPrimary, semanticLabel: l10n.pickedLabel),
                  )
                else
                  AppIconWidget(packageName: n.packageName, appName: appName, size: 40),
                const SizedBox(width: Space.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              n.title ?? l10n.noTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleMedium?.copyWith(
                                fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: Space.sm),
                          if (n.isStarred) ...[
                            Icon(Icons.star_rounded, size: 18, color: cs.primary, semanticLabel: l10n.statStarred),
                            const SizedBox(width: Space.xs),
                          ],
                          Text(
                            time,
                            style: context.text.labelMedium?.copyWith(
                              color: unread ? cs.primary : cs.onSurfaceVariant,
                              fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          if (unread)
                            Semantics(
                              label: l10n.statUnread,
                              child: Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(left: Space.sm),
                                decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                              ),
                            ),
                        ],
                      ),
                      if (text.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          n.isOwn ? l10n.chatYou(text) : text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyMedium?.copyWith(
                            color: unread ? cs.onSurface : cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (n.hasImage) ...[
                        const SizedBox(height: Space.sm),
                        KeptPicture(notification: n, height: 96),
                      ],
                      if (n.hasFile && !(n.isVideo && n.hasImage)) ...[
                        const SizedBox(height: Space.sm),
                        KeptFileTile(notification: n),
                      ],
                      const SizedBox(height: Space.sm),
                      Wrap(
                        spacing: Space.sm,
                        runSpacing: Space.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(appName, style: context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
                          ...badges,
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (onDismissed != null) {
      row = Dismissible(
        key: Key('notification_${n.id}'),
        direction: onStarred == null ? DismissDirection.endToStart : DismissDirection.horizontal,
        // A star leaves the row where it is.
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.endToStart) return true;
          onStarred?.call();
          return false;
        },
        onDismissed: (_) => onDismissed?.call(),
        background: Container(
          color: cs.primaryContainer,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: Space.xl),
          child: Icon(
            n.isStarred ? Icons.star_outline_rounded : Icons.star_rounded,
            color: cs.onPrimaryContainer,
          ),
        ),
        secondaryBackground: Container(
          color: cs.errorContainer,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: Space.xl),
          child: Icon(Icons.delete_outline_rounded, color: cs.onErrorContainer),
        ),
        child: row,
      );
    }

    return _EntryAnimation(id: n.id, index: index, child: row);
  }
}

class _Badge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final bool tabular;

  /// Where the icon says what the words alone do not.
  final String? spoken;

  const _Badge({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    this.tabular = false,
    this.spoken,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(Radii.sm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              semanticsLabel: spoken,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
                fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fades and lifts a row in - once.
///
/// The previous TweenAnimationBuilder restarted every time ListView.builder
/// rebuilt the row, so scrolling back up replayed the fade on rows the user
/// had already seen; and its "stagger" only varied the duration, so every row
/// started at the same moment. Rows now animate the first time they appear,
/// with a real per-row delay for the first screenful, and not at all when the
/// system asks for reduced motion.
class _EntryAnimation extends StatefulWidget {
  final int id;
  final int index;
  final Widget child;

  const _EntryAnimation({required this.id, required this.index, required this.child});

  /// Ids that have already played, shared across the app's lifetime.
  static final Set<int> _played = {};

  @override
  State<_EntryAnimation> createState() => _EntryAnimationState();
}

class _EntryAnimationState extends State<_EntryAnimation> with SingleTickerProviderStateMixin {
  static const int _length = 320;

  late final AnimationController _controller;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    // Stagger only the first screenful; anything further down appears as it is
    // scrolled to, with no extra wait. The wait is part of the animation, so
    // nothing is left running when the row is gone before its turn.
    final wait = 40 * widget.index.clamp(0, 8);
    _controller = AnimationController(vsync: this, duration: Duration(milliseconds: wait + _length));
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(wait / (wait + _length), 1, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.value > 0) return;
    final firstTime = _EntryAnimation._played.add(widget.id);
    if (!firstTime || MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // FadeTransition fades without rebuilding; only the small translate does.
    return FadeTransition(
      opacity: _curve,
      child: AnimatedBuilder(
        animation: _curve,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, 16 * (1 - _curve.value)),
          child: child,
        ),
      ),
    );
  }
}
