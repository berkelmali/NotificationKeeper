import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_tokens.dart';

/// The app's look, built from one Material 3 colour scheme.
///
/// The scheme is generated from the brand indigo with the "fidelity" variant,
/// which keeps the brand recognisable (the default variant washes it out to a
/// grey-violet) while every text and container pair still passes WCAG AA: body
/// and secondary text on every surface, labels on their containers, and the
/// primary colour used as text. Component themes live here too, so a switch,
/// a chip or a sheet looks the same on every screen instead of each screen
/// styling its own.
///
/// Typography is the platform font (Roboto on Android) on the Material type
/// scale. It used to be google_fonts' Inter, fetched from fonts.gstatic.com on
/// every launch; release builds have no INTERNET permission, so it never loaded
/// and only produced an error.
class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => fromScheme(brandScheme(Brightness.light));
  static ThemeData get darkTheme => fromScheme(brandScheme(Brightness.dark));

  /// The theme with what is chosen under Appearance: the wallpaper's colour
  /// ([seed]) instead of the app's own, and true black for the dark one.
  static ThemeData themeFor(Brightness brightness, {int? seed, bool black = false}) {
    final cs = seed == null
        ? brandScheme(brightness)
        : ColorScheme.fromSeed(seedColor: Color(0xFF000000 | seed), brightness: brightness);
    return fromScheme(black && brightness == Brightness.dark ? _black(cs) : cs);
  }

  /// On an OLED screen black pixels are off. The surfaces above it move closer
  /// to it, so text on them only gains contrast.
  static ColorScheme _black(ColorScheme cs) {
    Color deeper(Color c) => Color.lerp(c, Colors.black, 0.35)!;
    return cs.copyWith(
      surface: Colors.black,
      surfaceDim: Colors.black,
      surfaceContainerLowest: Colors.black,
      surfaceContainerLow: deeper(cs.surfaceContainerLow),
      surfaceContainer: deeper(cs.surfaceContainer),
      surfaceContainerHigh: deeper(cs.surfaceContainerHigh),
    );
  }

  static ColorScheme brandScheme(Brightness brightness) => ColorScheme.fromSeed(
        seedColor: AppColors.primaryStart,
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      );

  static ThemeData fromScheme(ColorScheme cs) {
    final base = ThemeData(useMaterial3: true, colorScheme: cs);
    final text = base.textTheme;
    const pill = StadiumBorder();
    const buttonSize = Size(64, 48);

    return base.copyWith(
      scaffoldBackgroundColor: cs.surface,
      extensions: [AppTokens.forBrightness(cs.brightness)],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
      ),
      // No titleTextStyle here: it would also replace the large title of
      // SliverAppBar.large, shrinking every screen's headline to body size.
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cs.surfaceContainer,
        indicatorColor: cs.secondaryContainer,
        elevation: 0,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected) ? cs.onSurface : cs.onSurfaceVariant,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? cs.onSecondaryContainer : cs.onSurfaceVariant,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: cs.surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: cs.onSurfaceVariant,
        titleTextStyle: text.bodyLarge?.copyWith(color: cs.onSurface),
        subtitleTextStyle: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.lg),
        minVerticalPadding: Space.md,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surfaceContainerHigh,
        hintStyle: text.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
        prefixIconColor: cs.onSurfaceVariant,
        suffixIconColor: cs.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.xl),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.xl),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.xl),
          borderSide: BorderSide(color: cs.primary, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm)),
        side: BorderSide(color: cs.outlineVariant),
        labelStyle: text.labelLarge?.copyWith(color: cs.onSurfaceVariant),
        secondaryLabelStyle: text.labelLarge?.copyWith(color: cs.onSecondaryContainer),
        selectedColor: cs.secondaryContainer,
        checkmarkColor: cs.onSecondaryContainer,
        iconTheme: IconThemeData(color: cs.onSurfaceVariant, size: 18),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: buttonSize, shape: pill),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: buttonSize, shape: pill),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: buttonSize, shape: pill),
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? const Icon(Icons.check_rounded) : null,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surfaceContainerLow,
        modalBackgroundColor: cs.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: cs.onSurfaceVariant.withValues(alpha: 0.4),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
      ),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 1, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: cs.primary),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: cs.inverseSurface, borderRadius: BorderRadius.circular(Radii.sm)),
        textStyle: text.bodySmall?.copyWith(color: cs.onInverseSurface),
      ),
    );
  }
}
