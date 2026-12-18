import 'package:flutter/material.dart';

/// REPSI TRACK palette: true black and white, photography, and one accent.
///
/// Flame orange only marks what is live, current or on the route. It is never
/// a button background or decoration. Things that are fine have no colour;
/// amber and red mean "needs attention", always next to a text label.
abstract final class AppColors {
  static const Color flame = Color(0xFFF15A24); // REPSI Flame Orange

  // Neutral, untinted surfaces.
  static const Color ink = Color(0xFF000000);
  static const Color background = ink;
  static const Color surface = Color(0xFF151515);
  static const Color surfaceRaised = Color(0xFF1F1F1F);
  static const Color surfaceHigh = Color(0xFF333333);
  static const Color border = Color(0xFF2A2A2A);
  static const Color borderStrong = Color(0xFF5C5C5C);

  // Text
  static const Color text = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFB0B0B0);
  static const Color textMuted = Color(0xFF8F8F8F);
  static const Color textDisabled = Color(0xFF666666);

  // Needs attention
  static const Color warning = Color(0xFFFFC800);
  static const Color danger = Color(0xFFFF3B4E);
}
