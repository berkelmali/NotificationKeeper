import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../../l10n/generated/app_localizations.dart';

class CustomBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;
    final reducedMotion = MediaQuery.of(context).disableAnimations;
    // New feature: labels are now built from AppLocalizations at runtime
    // instead of a static const list, since translated strings aren't
    // compile-time constants.
    final items = [
      _NavItem(icon: Icons.dashboard_rounded, label: l10n.dashboardTitle),
      _NavItem(icon: Icons.history_rounded, label: l10n.archiveTitle),
      _NavItem(icon: Icons.apps_rounded, label: l10n.navAppsLabel),
      _NavItem(icon: Icons.settings_rounded, label: l10n.settingsTitle),
    ];
    final idleColor = isDark ? AppColors.textTertiary : AppColors.textSecondaryLight;

    // The one surface that really floats over moving content (extendBody: true
    // lets the list scroll underneath), so it is also the one place a backdrop
    // blur is visible - frosted glass instead of a near-opaque slab.
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      // The shadow sits outside the clip, or ClipRRect would cut it off.
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceDark.withValues(alpha: 0.72)
                    : Colors.white.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark
                      ? AppColors.cardBorder
                      : AppColors.cardBorderLight,
                  width: 1,
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = constraints.maxWidth / items.length;
                  return Stack(
                    children: [
                      // One pill that slides to the chosen tab, rather than a
                      // pill per tab blinking on and off.
                      AnimatedPositioned(
                        duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                        left: currentIndex * itemWidth,
                        top: 0,
                        bottom: 0,
                        width: itemWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: AppColors.primaryGradient,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryStart.withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(items.length, (index) {
                          final item = items[index];
                          final isSelected = index == currentIndex;
                          final color = isSelected ? Colors.white : idleColor;
                          void select() {
                            if (!isSelected) HapticFeedback.selectionClick();
                            onTap(index);
                          }

                          return Expanded(
                            child: Semantics(
                              button: true,
                              selected: isSelected,
                              label: item.label,
                              // The tap has to be on this node: excluding the
                              // children's semantics drops the detector's own.
                              onTap: select,
                              excludeSemantics: true,
                              child: GestureDetector(
                                onTap: select,
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TweenAnimationBuilder<double>(
                                        tween: Tween(end: isSelected ? 1 : 0),
                                        duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 250),
                                        curve: Curves.easeOutBack,
                                        builder: (context, t, _) => Transform.scale(
                                          scale: 1 + 0.12 * t,
                                          child: Icon(item.icon, color: Color.lerp(idleColor, Colors.white, t), size: 22),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      AnimatedDefaultTextStyle(
                                        duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 200),
                                        style: TextStyle(
                                          fontSize: isSelected ? 11 : 10,
                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                          color: color,
                                        ),
                                        child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;

  const _NavItem({required this.icon, required this.label});
}
