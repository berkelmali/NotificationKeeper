import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import 'hourly_heatmap.dart';

/// When in the week notifications come: a row for each day from Monday, a cell
/// for each hour. The busiest one is outlined, and named in words below.
class WeeklyHeatmap extends StatelessWidget {
  /// counts[weekday 0-6][hour], Monday first.
  final List<List<int>> counts;

  const WeeklyHeatmap({super.key, required this.counts});

  static const days = 30;

  static List<List<int>> countsOf(Iterable<NotificationModel> notifications, DateTime now) {
    final counts = List.generate(7, (_) => List.filled(24, 0));
    final since = DateTime(now.year, now.month, now.day - days).millisecondsSinceEpoch;
    for (final n in notifications) {
      if (n.timestamp < since) continue;
      final at = DateTime.fromMillisecondsSinceEpoch(n.timestamp);
      counts[at.weekday - 1][at.hour]++;
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final steps = HourlyHeatmap.ramp(cs);
    final locale = Localizations.localeOf(context).toString();
    final label = context.text.labelSmall?.copyWith(color: cs.onSurfaceVariant);
    var (busyDay, busyHour, most) = (0, 0, 0);
    for (var d = 0; d < 7; d++) {
      for (var h = 0; h < 24; h++) {
        if (counts[d][h] > most) (busyDay, busyHour, most) = (d, h, counts[d][h]);
      }
    }
    // 5 January 1970 was a Monday.
    String day(DateFormat format, int d) => format.format(DateTime(1970, 1, 5 + d));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Column(
            children: [
              for (var d = 0; d < 7; d++)
                Row(
                  children: [
                    SizedBox(width: 36, child: Text(day(DateFormat.E(locale), d), style: label, maxLines: 1)),
                    for (var h = 0; h < 24; h++)
                      Expanded(
                        child: Container(
                          height: 16,
                          margin: const EdgeInsets.all(1),
                          decoration: BoxDecoration(
                            color: steps[most == 0 || counts[d][h] == 0 ? 0 : (counts[d][h] * 4 / most).ceil()],
                            borderRadius: BorderRadius.circular(3),
                            border: most > 0 && d == busyDay && h == busyHour
                                ? Border.all(color: cs.tertiary, width: 2)
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: Space.xs),
              Row(
                children: [
                  const SizedBox(width: 36),
                  for (final h in const [0, 6, 12, 18])
                    Expanded(child: Text('${h.toString().padLeft(2, '0')}:00', style: label)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.md),
        Text(
          most == 0
              ? l10n.weekHeatmapEmpty
              : l10n.weekHeatmapPeak(day(DateFormat.EEEE(locale), busyDay), '${busyHour.toString().padLeft(2, '0')}:00'),
          style: context.text.bodyMedium,
        ),
      ],
    );
  }
}
