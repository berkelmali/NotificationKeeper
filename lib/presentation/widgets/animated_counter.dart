import 'package:flutter/material.dart';

/// A number that counts up to its new value.
///
/// Digits are all the same width, so the number does not jitter sideways while
/// it counts, and with reduced motion it simply shows the value.
class AnimatedCounter extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final Duration duration;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.style,
    this.duration = const Duration(milliseconds: 800),
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: MediaQuery.of(context).disableAnimations ? Duration.zero : duration,
      curve: Curves.easeOutCubic,
      builder: (context, val, child) {
        return Text(
          val.round().toString(),
          style: textStyle,
        );
      },
    );
  }
}
