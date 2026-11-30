import 'package:flutter/material.dart';

/// The brand's own colours - and nothing else.
///
/// Every colour a screen draws text or surfaces with comes from the theme
/// (`context.colors`, `context.tokens`), generated from [primaryStart] and
/// checked for contrast in both themes. The fixed palette that used to live
/// here could not be right in a light and a dark theme at once: its grey
/// "tertiary" text sat at about 2:1 on dark cards, and one border was even
/// written as ARGB the wrong way round.
class AppColors {
  AppColors._();

  /// Brand indigo: the seed the whole colour scheme is generated from.
  static const Color primaryStart = Color(0xFF6366F1);
  static const Color primaryEnd = Color(0xFF8B5CF6);

  /// For brand moments only (onboarding artwork), never behind text.
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryStart, primaryEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient accentGradient = LinearGradient(
    colors: [Color(0xFF06B6D4), Color(0xFF3B82F6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const List<Color> _playful = [
    Color(0xFF6366F1),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFF59E0B),
    Color(0xFF10B981),
    Color(0xFF06B6D4),
    Color(0xFF3B82F6),
  ];

  /// A stable colour per app, for decoration (Pop the noise's bubbles).
  static Color colorForPackage(String packageName) => _playful[packageName.hashCode.abs() % _playful.length];
}
