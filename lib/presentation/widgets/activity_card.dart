import 'package:flutter/material.dart';
import '../../domain/models/stats_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../theme/app_tokens.dart';
import 'animated_counter.dart';
import 'app_card.dart';
import 'app_icon_widget.dart';

/// Today at a glance: how many notifications arrived, compared with yesterday,
/// and which app sent the most. A number with nothing to compare it to says
/// nothing, so the comparison is part of the number. Tapping opens the full
/// statistics.
class ActivityCard extends StatelessWidget {
  final StatsModel stats;
  final VoidCallback onOpenStatistics;

  /// "Today" for the comparison; injectable for tests.
  final DateTime? now;

  const ActivityCard({super.key, required this.stats, required this.onOpenStatistics, this.now});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final today = (now ?? DateTime.now());
    final todayCount = stats.todayCount;
    final yesterdayCount = stats.countOn(today.subtract(const Duration(days: 1)));
    final loudest = stats.topApps.isEmpty ? null : stats.topApps.first;

    final (IconData trendIcon, String trendLabel) = todayCount > yesterdayCount
        ? (Icons.trending_up_rounded, l10n.statTrendUp)
        : todayCount < yesterdayCount
            ? (Icons.trending_down_rounded, l10n.statTrendDown)
            : (Icons.trending_flat_rounded, l10n.statTrendSame);

    return AppCard(
      onTap: onOpenStatistics,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(l10n.statToday, style: context.text.titleSmall?.copyWith(color: cs.onSurfaceVariant)),
              const Spacer(),
              Text(l10n.statisticsTitle, style: context.text.labelLarge?.copyWith(color: cs.primary)),
              Icon(Icons.chevron_right_rounded, color: cs.primary),
            ],
          ),
          const SizedBox(height: Space.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AnimatedCounter(
                value: todayCount,
                style: context.text.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: cs.onSurface),
              ),
              const SizedBox(width: Space.md),
              Semantics(
                label: '$trendLabel, ${l10n.statComparedYesterday(yesterdayCount)}',
                excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.xs),
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer,
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(trendIcon, size: 18, color: cs.onSecondaryContainer),
                      const SizedBox(width: Space.xs),
                      Text(
                        l10n.statComparedYesterday(yesterdayCount),
                        style: context.text.labelLarge?.copyWith(color: cs.onSecondaryContainer),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (loudest != null) ...[
            const SizedBox(height: Space.md),
            Row(
              children: [
                AppIconWidget(packageName: loudest.key, size: 24),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Text(
                    l10n.activityLoudestOverall(context.appLabel(loudest.key), loudest.value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
