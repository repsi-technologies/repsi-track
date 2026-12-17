import 'package:flutter/material.dart';

/// REPSI TRACK palette. Brand values come from the REPSI design system
/// (repsi/app/mobile/lib/app/theme/app_colors.dart, "Ink" + dark theme), so
/// REPSI TRACK reads as part of the same product family.
///
/// One accent: Flame Orange. Green/amber/red appear only as *status* colours
/// (GPS fix, online, SOS), always paired with a text label.
abstract final class AppColors {
  // Brand
  static const Color flame = Color(0xFFF15A24); // REPSI Flame Orange
  static const Color flameBright = Color(
    0xFFFF6B1A,
  ); // accent text/marks on ink
  static const Color flameDeep = Color(0xFFC94715);
  static const Color flameSoft = Color(0x2EF15A24); // 18 % tint
  static const Color ember = Color(0xFFFFA800); // gradient start (logo slash)

  /// Hero cards, primary CTAs, route lines: bright flame → deep ember.
  static const List<Color> energyGradient = [
    Color(0xFFFF8A3D),
    Color(0xFFE25822),
    Color(0xFFB83A0C),
  ];

  /// Logo slash gradient, used sparingly (splash, start button glow).
  static const List<Color> slashGradient = [
    ember,
    Color(0xFFE25822),
    Color(0xFFFF3300),
  ];

  // Ink surfaces (dark-first app)
  static const Color ink = Color(0xFF0B0C0E);
  static const Color background = Color(0xFF101114);
  static const Color surface = Color(0xFF1A1B1F);
  static const Color surfaceRaised = Color(0xFF232429);
  static const Color surfaceHigh = Color(0xFF2C2E34);
  static const Color border = Color(0xFF2A2D33);
  static const Color borderStrong = Color(0xFF3A3F48);

  // Text
  static const Color text = Color(0xFFF5F5F5);
  static const Color textSecondary = Color(0xFFA1A1AA);
  static const Color textMuted = Color(0xFF8C9099);
  static const Color textDisabled = Color(0xFF5E626A);

  // Status (never the brand accent)
  static const Color success = Color(0xFF34D399);
  static const Color warning = Color(0xFFFACC15);
  static const Color danger = Color(0xFFF43F5E);
  static const Color info = Color(0xFF94A3B8);

  static Color soft(Color c) => c.withValues(alpha: 0.16);
}
