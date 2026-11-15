import 'package:flutter/material.dart';

/// Colours the app needs that Material's [ColorScheme] has no role for:
/// a recalled (deleted) message, a kept code, a success state.
///
/// Each one is derived the same way the scheme is - a Material 3 tonal palette
/// from a seed - so it gets the same contrast guarantees: the "on" colour on its
/// container, and the colour itself as text on the app's surfaces, pass WCAG AA
/// in both themes.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  /// A message its sender deleted. Amber: noticeable without reading as an
  /// error, because nothing went wrong on this phone.
  final Color recalled;
  final Color recalledContainer;
  final Color onRecalledContainer;

  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;

  const AppTokens({
    required this.recalled,
    required this.recalledContainer,
    required this.onRecalledContainer,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
  });

  static const Color _amber = Color(0xFFF59E0B);
  static const Color _green = Color(0xFF10B981);

  factory AppTokens.forBrightness(Brightness brightness) {
    ColorScheme tones(Color seed) => ColorScheme.fromSeed(
          seedColor: seed,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        );
    final amber = tones(_amber);
    final green = tones(_green);
    return AppTokens(
      recalled: amber.primary,
      recalledContainer: amber.primaryContainer,
      onRecalledContainer: amber.onPrimaryContainer,
      success: green.primary,
      successContainer: green.primaryContainer,
      onSuccessContainer: green.onPrimaryContainer,
    );
  }

  @override
  AppTokens copyWith({
    Color? recalled,
    Color? recalledContainer,
    Color? onRecalledContainer,
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
  }) {
    return AppTokens(
      recalled: recalled ?? this.recalled,
      recalledContainer: recalledContainer ?? this.recalledContainer,
      onRecalledContainer: onRecalledContainer ?? this.onRecalledContainer,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
    );
  }

  @override
  AppTokens lerp(covariant AppTokens? other, double t) {
    if (other == null) return this;
    return AppTokens(
      recalled: Color.lerp(recalled, other.recalled, t)!,
      recalledContainer: Color.lerp(recalledContainer, other.recalledContainer, t)!,
      onRecalledContainer: Color.lerp(onRecalledContainer, other.onRecalledContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer: Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
    );
  }
}

/// Spacing and corner radii. Screens use these instead of one-off numbers, so
/// a gap means the same thing everywhere.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// The page's side margin.
  static const double page = 16;
}

abstract final class Radii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 20;
  static const double xl = 28;
}

/// Short access to the theme from any widget: `context.colors.primary`,
/// `context.text.titleMedium`, `context.tokens.recalled`.
extension ThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
}
