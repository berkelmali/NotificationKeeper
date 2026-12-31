import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/app_info_model.dart';
import '../../domain/models/notification_model.dart';
import '../../domain/text/search_query.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_list_provider.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/chat_time.dart';
import '../util/copy_notification.dart';
import '../util/open_app.dart';
import '../widgets/app_choices_card.dart';
import '../widgets/app_icon_widget.dart';
import '../widgets/app_search_field.dart';
import '../widgets/date_header.dart';
import '../widgets/notification_card.dart';
import '../widgets/notification_detail_sheet.dart';

/// One app's notifications, with its counts, and a pause.
///
/// It reads the archive live instead of keeping a copy of its own: the copy
/// went stale (a star or a read in the details did not show here), and its
/// "undo" only reloaded a row that was already gone from the database. Now a
/// delete is the same real, undoable delete as everywhere else.
class AppDetailScreen extends StatefulWidget {
  final String packageName;
  final String appName;

  const AppDetailScreen({super.key, required this.packageName, required this.appName});

  @override
  State<AppDetailScreen> createState() => _AppDetailScreenState();
}

class _AppDetailScreenState extends State<AppDetailScreen> {
  final _search = TextEditingController();

  String get packageName => widget.packageName;
  String get appName => widget.appName;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _deleteAll(NotificationProvider provider, int count) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.appDeleteAllTitle(appName)),
        content: Text(l10n.appDeleteAllBody(count)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelAction)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.error),
            child: Text(l10n.deleteAllAction),
          ),
        ],
      ),
    );
    if (sure != true) return;
    final deleted = await provider.deleteFrom(packageName);
    // It takes a while with many files: the user may have left already.
    if (deleted && (route?.isCurrent ?? false)) navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(deleted ? l10n.selectionDeleted(count) : l10n.deleteFailed)));
  }

  static String _dayLabel(AppLocalizations l10n, DateTime date, DateTime now) {
    final days = daysAgo(date, now);
    if (days <= 0) return l10n.dateGroupToday;
    if (days == 1) return l10n.dateGroupYesterday;
    if (days < 7) return l10n.dateGroupThisWeek;
    if (days < 30) return l10n.dateGroupLast30Days;
    return l10n.dateGroupOlder;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<NotificationProvider>();
    final now = DateTime.now();
    final notifications =
        provider.allNotifications.where((n) => n.packageName == packageName && !provider.isPendingDelete(n.id)).toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final today = notifications
        .where((n) => daysAgo(DateTime.fromMillisecondsSinceEpoch(n.timestamp), now) == 0)
        .length;
    final starred = notifications.where((n) => n.isStarred).length;
    final query = SearchQuery.parse(_search.text);
    final shown = [for (final n in notifications) if (query.matches(n, (_) => appName)) n];

    final items = <Object>[];
    String? lastLabel;
    for (final n in shown) {
      final label = _dayLabel(l10n, DateTime.fromMillisecondsSinceEpoch(n.timestamp), now);
      if (label != lastLabel) {
        items.add(label);
        lastLabel = label;
      }
      items.add(n);
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Row(
              children: [
                // A large app bar builds its title twice, once for each of its
                // heights. The icon from the list flies to the open one.
                Builder(
                  builder: (context) => HeroMode(
                    enabled: context.findAncestorWidgetOfExactType<NavigationToolbar>() == null,
                    child: Hero(
                      tag: 'app_icon_$packageName',
                      child: AppIconWidget(packageName: packageName, appName: appName, size: 32),
                    ),
                  ),
                ),
                const SizedBox(width: Space.md),
                Flexible(child: Text(appName, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
            actions: [
              IconButton(
                tooltip: l10n.openAppAction(appName),
                onPressed: () => openApp(context, packageName),
                icon: const Icon(Icons.open_in_new_rounded),
              ),
              _PauseMenu(packageName: packageName, appName: appName),
              if (notifications.isNotEmpty)
                IconButton(
                  tooltip: l10n.appDeleteAllAction,
                  onPressed: () => _deleteAll(provider, notifications.length),
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
              const SizedBox(width: Space.sm),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.sm),
              child: Row(
                children: [
                  Expanded(
                    child: _Count(label: l10n.statTotal, value: notifications.length, icon: Icons.inventory_2_outlined),
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: _Count(label: l10n.statToday, value: today, icon: Icons.today_rounded),
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: _Count(label: l10n.statStarred, value: starred, icon: Icons.star_outline_rounded),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.sm),
              child: AppChoicesCard(packageName: packageName),
            ),
          ),
          if (notifications.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.sm),
                child: AppSearchField(
                  controller: _search,
                  hintText: l10n.searchHint,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          if (shown.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  notifications.isEmpty ? l10n.noNotifications : l10n.noNotificationsFound,
                  style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                if (item is String) return DateHeader(label: item);
                final n = item as NotificationModel;
                return NotificationCard(
                  notification: n,
                  index: index,
                  onTap: () => NotificationDetailSheet.show(context, n),
                  onLongPress: () => copyNotification(context, n),
                  onDismissed: () =>
                      NotificationDetailSheet.deleteWithUndo(ScaffoldMessenger.of(context), provider, n.id, l10n),
                );
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: Space.xxl)),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;

  const _Count({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(Radii.lg)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: cs.primary),
          const SizedBox(height: Space.sm),
          Text(
            '$value',
            style: context.text.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Stops saving one app's notifications for a while, without switching it off
/// for good. The phone still shows them: this is no mute. Nothing is saved of an
/// app that is switched off, so there is nothing to pause.
class _PauseMenu extends StatelessWidget {
  final String packageName;
  final String appName;

  const _PauseMenu({required this.packageName, required this.appName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final appList = context.watch<AppListProvider>();
    AppInfoModel? current;
    for (final a in appList.allApps) {
      if (a.packageName == packageName) current = a;
    }
    if (current == null || !current.isMonitored) return const SizedBox.shrink();
    final paused = current.isSnoozed;
    final messenger = ScaffoldMessenger.of(context);
    final locale = Localizations.localeOf(context).toString();

    return PopupMenuButton<int>(
      tooltip: paused ? l10n.pausedUntil(pauseEnd(current.snoozedUntil!, locale)) : l10n.snoozeTooltip,
      icon: Icon(paused ? Icons.pause_circle_rounded : Icons.pause_circle_outline_rounded),
      style: paused ? IconButton.styleFrom(backgroundColor: context.tokens.recalledContainer) : null,
      onSelected: (minutes) {
        if (minutes == -1) {
          appList.unsnoozeApp(packageName);
          messenger.showSnackBar(SnackBar(content: Text(l10n.appUnsnoozed(appName))));
        } else {
          appList.snoozeApp(packageName, minutes);
          messenger.showSnackBar(SnackBar(content: Text(l10n.appSnoozed(appName))));
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Text(
            paused ? l10n.pausedUntil(pauseEnd(current!.snoozedUntil!, locale)) : l10n.pauseExplained,
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ),
        PopupMenuItem(value: 60, child: Text(l10n.snooze1Hour)),
        PopupMenuItem(value: 480, child: Text(l10n.snooze8Hours)),
        PopupMenuItem(value: 1440, child: Text(l10n.snooze24Hours)),
        if (paused) PopupMenuItem(value: -1, child: Text(l10n.cancelSnooze)),
      ],
    );
  }
}
