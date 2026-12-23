import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../domain/models/stats_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../providers/stats_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/animated_counter.dart';
import '../widgets/app_card.dart';
import '../widgets/app_icon_widget.dart';
import '../widgets/hourly_heatmap.dart';
import '../providers/settings_provider.dart';
import '../widgets/spending_card.dart';
import '../widgets/weekly_heatmap.dart';
import 'app_detail_screen.dart';

/// Statistics: when notifications arrive and who sends them. Reached from the
/// Apps tab's activity card - it is reference, not the first thing anyone
/// needs on opening the app, which is why it is no longer a tab of its own.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StatisticsScreen()));
  }

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final stats = context.read<StatsProvider>();
    final notifications = context.read<NotificationProvider>();
    await stats.fetchStats();
    stats.computeHourlyFromNotifications(notifications.allNotifications);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final statsProvider = context.watch<StatsProvider>();
    final stats = statsProvider.stats;
    final unread = context.select<NotificationProvider, int>((p) => p.allNotifications.where((n) => !n.isRead).length);
    final now = DateTime.now();

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.xl, Space.page, Space.md),
          child: Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        );

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text(l10n.statisticsTitle)),
            if (stats == null)
              const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
            else ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                sliver: SliverGrid.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: Space.md,
                  crossAxisSpacing: Space.md,
                  childAspectRatio: 1.55,
                  children: [
                    _Metric(
                      label: l10n.statToday,
                      value: stats.todayCount,
                      note: l10n.statComparedYesterday(stats.countOn(now.subtract(const Duration(days: 1)))),
                      icon: Icons.today_rounded,
                    ),
                    _Metric(label: l10n.statThisWeek, value: stats.weekCount, icon: Icons.date_range_rounded),
                    _Metric(label: l10n.statTotal, value: stats.totalCount, icon: Icons.inventory_2_outlined),
                    _Metric(label: l10n.statUnread, value: unread, icon: Icons.mark_email_unread_outlined),
                    _Metric(label: l10n.statCodesToday, value: stats.otpCountToday, icon: Icons.key_rounded),
                    _Metric(label: l10n.statRecalled, value: stats.recalledTodayCount, icon: Icons.undo_rounded),
                  ],
                ),
              ),
              if (stats.quietHoursSkippedToday > 0)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Space.page, Space.md, Space.page, 0),
                    child: Row(
                      children: [
                        Icon(Icons.do_not_disturb_on_rounded, size: 18, color: context.colors.onSurfaceVariant),
                        const SizedBox(width: Space.sm),
                        Expanded(
                          child: Text(
                            l10n.quietHoursCapturedToday(stats.quietHoursSkippedToday),
                            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              SliverToBoxAdapter(child: section(l10n.activityHeatmap)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: AppCard(
                    child: HourlyHeatmap(hourlyData: statsProvider.hourlyActivity, peakHour: statsProvider.peakHour),
                  ),
                ),
              ),
              SliverToBoxAdapter(child: section(l10n.weekHeatmapTitle(WeeklyHeatmap.days))),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: AppCard(
                    child: WeeklyHeatmap(
                      counts: WeeklyHeatmap.countsOf(context.watch<NotificationProvider>().allNotifications, now),
                    ),
                  ),
                ),
              ),
              if (context.select<SettingsProvider, bool>((s) => s.spendingCard)) ...[
                SliverToBoxAdapter(child: section(l10n.spendingTitle)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.page),
                    child: SpendingCard(payments: context.watch<NotificationProvider>().payments, now: now),
                  ),
                ),
              ],
              if (stats.dailyCounts.isNotEmpty) ...[
                SliverToBoxAdapter(child: section(l10n.weeklyTrend)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.page),
                    child: AppCard(
                      padding: const EdgeInsets.fromLTRB(Space.lg, Space.xl, Space.lg, Space.md),
                      child: SizedBox(height: 180, child: _WeeklyChart(dailyCounts: stats.dailyCounts)),
                    ),
                  ),
                ),
              ],
              if (stats.topApps.isNotEmpty) ...[
                SliverToBoxAdapter(child: section(l10n.topApps)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.page),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(vertical: Space.sm),
                      child: Column(
                        children: [for (final entry in stats.topApps) _TopAppRow(entry: entry, max: stats.topApps.first.value)],
                      ),
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: Space.xxl)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final int value;
  final String? note;
  final IconData icon;

  const _Metric({required this.label, required this.value, required this.icon, this.note});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: cs.primary),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelLarge?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          AnimatedCounter(
            value: value,
            style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w700, color: cs.onSurface),
          ),
          if (note != null)
            Text(note!, style: context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant))
          else
            const SizedBox.shrink(),
        ],
      ),
    );
  }
}

class _TopAppRow extends StatelessWidget {
  final MapEntry<String, int> entry;
  final int max;

  const _TopAppRow({required this.entry, required this.max});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final name = context.appLabel(entry.key);
    return ListTile(
      leading: AppIconWidget(packageName: entry.key, appName: name, size: 36),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: Space.xs),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.sm),
          child: LinearProgressIndicator(
            value: max > 0 ? entry.value / max : 0,
            minHeight: 6,
            backgroundColor: cs.surfaceContainerHighest,
          ),
        ),
      ),
      // One width for every count, so the bars all end in the same place.
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48),
        child: Text(
          '${entry.value}',
          textAlign: TextAlign.end,
          style: context.text.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => AppDetailScreen(packageName: entry.key, appName: name)),
      ),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  final List<DailyCount> dailyCounts;

  const _WeeklyChart({required this.dailyCounts});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    // The days are named in the app's language, not the phone's default.
    final locale = Localizations.localeOf(context).toString();
    final maxY = dailyCounts.fold<double>(0, (max, dc) => dc.count > max ? dc.count.toDouble() : max);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY > 0 ? maxY * 1.2 : 10,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => cs.inverseSurface,
            getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
              '${rod.toY.toInt()}',
              TextStyle(color: cs.onInverseSurface, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= dailyCounts.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: Space.sm),
                  child: Text(
                    DateFormat.E(locale).format(dailyCounts[index].date),
                    style: context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: [
          for (var i = 0; i < dailyCounts.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: dailyCounts[i].count.toDouble(),
                  color: cs.primary,
                  width: 22,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.sm)),
                  backDrawRodData: BackgroundBarChartRodData(
                    show: true,
                    toY: maxY > 0 ? maxY * 1.2 : 10,
                    color: cs.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
