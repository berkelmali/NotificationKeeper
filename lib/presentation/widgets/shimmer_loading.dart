import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/app_colors.dart';

/// Placeholder while a list loads: cards shaped like the ones about to appear
/// (an icon, a title, a line of text), so the screen does not jump when they
/// do. The shimmer stops with reduced motion.
class ShimmerLoading extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const ShimmerLoading({
    super.key,
    this.itemCount = 4,
    this.itemHeight = 80,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.surfaceDark : Colors.white;
    final boneColor = isDark ? AppColors.cardDark : const Color(0xFFE2E8F0);
    final shineColor = isDark ? Color.lerp(AppColors.cardDark, Colors.white, 0.1)! : const Color(0xFFF8FAFC);
    final shimmering = !MediaQuery.of(context).disableAnimations;
    final avatar = (itemHeight - 32).clamp(24.0, 44.0);

    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: itemCount,
      padding: const EdgeInsets.all(16),
      itemBuilder: (context, index) {
        return Container(
          height: itemHeight,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? AppColors.cardBorder : AppColors.cardBorderLight),
          ),
          // Only the bones shimmer: the shimmer paints every opaque pixel of
          // its child, so the card itself has to stay outside it.
          child: Shimmer.fromColors(
            baseColor: boneColor,
            highlightColor: shineColor,
            enabled: shimmering,
            child: Row(
              children: [
                Container(
                  width: avatar,
                  height: avatar,
                  decoration: BoxDecoration(color: boneColor, borderRadius: BorderRadius.circular(avatar / 3)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Varying widths read as text rather than as a grid.
                      FractionallySizedBox(
                        widthFactor: index.isEven ? 0.55 : 0.4,
                        child: _Bone(height: 12, color: boneColor),
                      ),
                      const SizedBox(height: 10),
                      FractionallySizedBox(
                        widthFactor: index.isEven ? 0.85 : 0.7,
                        child: _Bone(height: 10, color: boneColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                _Bone(height: 10, width: 36, color: boneColor),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Bone extends StatelessWidget {
  final double height;
  final double? width;
  final Color color;

  const _Bone({required this.height, this.width, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height / 2)),
    );
  }
}
