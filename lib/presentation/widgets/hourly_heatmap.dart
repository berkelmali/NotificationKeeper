import 'package:flutter/material.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';

/// Notifications by hour of the day, as one row of 24 cells: the darker the
/// cell, the more arrived in that hour. The busiest hour is outlined and also
/// named in words, so the answer does not depend on telling shades apart.
class HourlyHeatmap extends StatelessWidget {
  final List<int> hourlyData; // 24 elements
  final int peakHour;

  const HourlyHeatmap({super.key, required this.hourlyData, required this.peakHour});

  /// Five steps from "none" to "most", on the scheme's own colours.
  static List<Color> ramp(ColorScheme cs) => [
        cs.surfaceContainerHighest,
        Color.lerp(cs.primaryContainer, cs.primary, 0.15)!,
        Color.lerp(cs.primaryContainer, cs.primary, 0.45)!,
        Color.lerp(cs.primaryContainer, cs.primary, 0.75)!,
        cs.primary,
      ];

  static String _hour(int hour) => '${hour.toString().padLeft(2, '0')}:00';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final steps = ramp(cs);
    final maxVal = hourlyData.fold<int>(0, (a, b) => a > b ? a : b);
    final labelStyle = context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant);

    Color colorFor(int count) {
      if (count <= 0 || maxVal == 0) return steps[0];
      final intensity = count / maxVal;
      if (intensity <= 0.25) return steps[1];
      if (intensity <= 0.5) return steps[2];
      if (intensity <= 0.75) return steps[3];
      return steps[4];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 64,
          child: Row(
            children: List.generate(24, (hour) {
              final isPeak = hour == peakHour && maxVal > 0;
              return Expanded(
                child: Tooltip(
                  message: l10n.heatmapTooltip(_hour(hour), hourlyData[hour]),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: colorFor(hourlyData[hour]),
                      borderRadius: BorderRadius.circular(4),
                      border: isPeak ? Border.all(color: cs.tertiary, width: 2) : null,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: Space.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [for (final h in const [0, 6, 12, 18, 23]) Text(_hour(h), style: labelStyle)],
        ),
        const SizedBox(height: Space.md),
        Row(
          children: [
            Text(l10n.heatmapLess, style: labelStyle),
            const SizedBox(width: Space.xs),
            for (final c in steps)
              Container(
                width: 14,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
              ),
            const SizedBox(width: Space.xs),
            Text(l10n.heatmapMore, style: labelStyle),
            const Spacer(),
            if (maxVal > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.xs),
                decoration: BoxDecoration(
                  color: cs.tertiaryContainer,
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                child: Text(
                  l10n.heatmapPeak(_hour(peakHour)),
                  style: context.text.labelMedium?.copyWith(
                    color: cs.onTertiaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
