import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/app_info_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_list_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/stats_provider.dart';
import '../theme/app_tokens.dart';
import '../util/chat_time.dart';
import '../widgets/activity_card.dart';
import '../widgets/app_icon_widget.dart';
import '../widgets/app_search_field.dart';
import '../widgets/noise_pop_card.dart';
import '../widgets/pause_sheet.dart';
import '../widgets/shimmer_loading.dart';
import 'app_detail_screen.dart';
import 'statistics_screen.dart';
import 'noise_pop_screen.dart';

/// Apps: which apps are kept, and how loud each one is.
///
/// Today's activity sits on top (it opens the full statistics), then Pop the
/// noise, then the apps themselves - the kept ones first, busiest at the top,
/// the rest alphabetically to scan for one to switch on.
class AppsScreen extends StatefulWidget {
  const AppsScreen({super.key});

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

class _AppsScreenState extends State<AppsScreen> with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppListProvider>().fetchApps();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openStatistics() {
    StatisticsScreen.open(context);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<AppListProvider>();
    final stats = context.watch<StatsProvider>().stats;
    // The archive's own numbers, so that they follow what arrives and what is
    // deleted, as the ones on the card above do. Null until it has been read.
    final counts = context.select<NotificationProvider, Map<String, int>?>(
      (p) => p.isLoading && p.allNotifications.isEmpty ? null : p.countByApp,
    );
    // Out of the way while searching, or they push what was found behind the
    // keyboard.
    final showActivity = stats != null && stats.totalCount > 0 && _searchController.text.trim().isEmpty;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => Future.wait([provider.fetchApps(), context.read<StatsProvider>().fetchStats()]),
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: Text(l10n.navAppsLabel),
              actions: [_AppsMenu(provider: provider)],
            ),
            // Always there, if only empty: a sliver that comes and goes would
            // take the focus out of the search field below it.
            SliverToBoxAdapter(
              child: AnimatedSize(
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: !showActivity
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ActivityCard(stats: stats, onOpenStatistics: _openStatistics),
                            const SizedBox(height: Space.md),
                            NoisePopCard(onTap: () => NoisePopScreen.open(context, stats.appCounts)),
                          ],
                        ),
                      ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: AppSearchField(
                  controller: _searchController,
                  hintText: l10n.appsSearchHint,
                  onChanged: provider.search,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.page, Space.md, Space.page, Space.xs),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: Space.sm,
                        children: [
                          for (final (mode, label) in [
                            ('all', l10n.filterAll),
                            ('monitored', l10n.filterMonitored),
                            ('unmonitored', l10n.filterOff),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              selected: provider.viewMode == mode,
                              onSelected: (_) => provider.setViewMode(mode),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.page, Space.xs, Space.page, Space.xs),
                child: Text(
                  l10n.appsMonitoredCount(provider.monitoredCount, provider.totalCount),
                  style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ),
            ),
            if (provider.isLoading && provider.apps.isEmpty)
              const SliverToBoxAdapter(child: ShimmerLoading(itemHeight: 64))
            else if (provider.apps.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    l10n.noAppsFound,
                    style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
              )
            else
              SliverList.builder(
                itemCount: provider.apps.length,
                itemBuilder: (context, i) {
                  final app = provider.apps[i];
                  return _AppRow(
                    app: app,
                    count: counts == null ? app.notificationCount : counts[app.packageName] ?? 0,
                    provider: provider,
                  );
                },
              ),
            const SliverToBoxAdapter(child: SizedBox(height: Space.lg)),
          ],
        ),
      ),
    );
  }
}

class _AppRow extends StatelessWidget {
  final AppInfoModel app;
  final int count;
  final AppListProvider provider;

  const _AppRow({required this.app, required this.count, required this.provider});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final paused = app.isMonitored && app.isSnoozed;
    // Switched on, but nothing is being saved: that has to show.
    final subtitle = paused
        ? l10n.pausedUntil(pauseEnd(app.snoozedUntil!, locale))
        : count > 0
            ? l10n.appsNotificationCount(count)
            : (app.isMonitored ? l10n.appsNothingKeptYet : null);

    return ListTile(
      leading: Hero(
        tag: 'app_icon_${app.packageName}',
        child: AppIconWidget(packageName: app.packageName, appName: app.appName, size: 40),
      ),
      title: Text(app.appName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, style: paused ? TextStyle(color: context.tokens.recalled, fontWeight: FontWeight.w600) : null),
      // Labelled, so a screen reader says which app the switch keeps.
      trailing: Semantics(
        label: l10n.appsKeepToggle(app.appName),
        child: Switch(
          value: app.isMonitored,
          onChanged: (value) => provider.toggleApp(app.packageName, value),
        ),
      ),
      onLongPress: app.isMonitored ? () => showPauseSheet(context, app) : null,
      onTap: count > 0
          ? () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AppDetailScreen(packageName: app.packageName, appName: app.appName),
                ),
              )
          : () => provider.toggleApp(app.packageName, !app.isMonitored),
    );
  }
}

class _AppsMenu extends StatelessWidget {
  final AppListProvider provider;

  const _AppsMenu({required this.provider});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (value) {
        switch (value) {
          case 'select_all':
            provider.setAllMonitored(true);
          case 'deselect_all':
            provider.setAllMonitored(false);
          case 'system_apps':
            provider.setShowSystemApps(!provider.showSystemApps);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'select_all',
          child: ListTile(leading: const Icon(Icons.select_all_rounded), title: Text(l10n.selectAllAction)),
        ),
        PopupMenuItem(
          value: 'deselect_all',
          child: ListTile(leading: const Icon(Icons.deselect_rounded), title: Text(l10n.deselectAllAction)),
        ),
        const PopupMenuDivider(),
        CheckedPopupMenuItem(
          value: 'system_apps',
          checked: provider.showSystemApps,
          child: Text(l10n.showSystemApps),
        ),
      ],
    );
  }
}
