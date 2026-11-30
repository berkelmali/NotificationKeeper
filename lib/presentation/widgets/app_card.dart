import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_tokens.dart';

/// The app's card: a Material 3 filled surface one tone above the page.
///
/// It used to be frosted glass with a hairline border. On a flat background the
/// blur was invisible and the borders made every card a box inside a box; a
/// tonal fill separates the card from the page on its own, the way current
/// Android apps do. Tappable cards get the standard ripple plus a light haptic
/// tick.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final double borderRadius;

  /// Overrides the fill; defaults to the scheme's container colour.
  final Color? color;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.borderRadius = Radii.lg,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final inner = Padding(padding: padding ?? const EdgeInsets.all(Space.lg), child: child);
    final card = Material(
      color: color ?? context.colors.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(borderRadius)),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? inner
          : InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap!();
              },
              child: inner,
            ),
    );
    return margin == null ? card : Padding(padding: margin!, child: card);
  }
}
