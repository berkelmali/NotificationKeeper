import 'package:flutter/material.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';

/// The way into Pop the noise: a small, playful card next to the apps it is
/// about.
class NoisePopCard extends StatelessWidget {
  final VoidCallback onTap;

  const NoisePopCard({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    // A quiet surface with a bright icon: playful, without outshouting the
    // list of apps it sits above.
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: cs.tertiary, shape: BoxShape.circle),
            child: Icon(Icons.bubble_chart_rounded, color: cs.onTertiary),
          ),
          const SizedBox(width: Space.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.noisePopTitle,
                  style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.noisePopCardSubtitle,
                  style: context.text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }
}
