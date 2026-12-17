import 'package:flutter/material.dart';

import 'app_colors.dart';

/// IBM Plex Sans (REPSI's family), bundled in assets/fonts so it works
/// offline. Metrics use tabular figures so numbers don't jitter while riding.
abstract final class AppTypography {
  static const String family = 'IBMPlexSans';
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  /// Giant live metric (speed on the ride screen).
  static const TextStyle metricXL = TextStyle(
    fontFamily: family,
    fontSize: 72,
    height: 1,
    fontWeight: FontWeight.w700,
    letterSpacing: -2,
    color: AppColors.text,
    fontFeatures: tabular,
  );

  static const TextStyle metricL = TextStyle(
    fontFamily: family,
    fontSize: 34,
    height: 1.05,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    color: AppColors.text,
    fontFeatures: tabular,
  );

  static const TextStyle metricM = TextStyle(
    fontFamily: family,
    fontSize: 22,
    height: 1.1,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
    fontFeatures: tabular,
  );

  /// Small caps-style label above a metric ("DISTANCE").
  static const TextStyle overline = TextStyle(
    fontFamily: family,
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.1,
    color: AppColors.textMuted,
  );

  static TextTheme textTheme() {
    const base = TextStyle(fontFamily: family, color: AppColors.text);
    const secondary = TextStyle(
      fontFamily: family,
      color: AppColors.textSecondary,
    );
    return TextTheme(
      displaySmall: base.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        height: 1.1,
      ),
      headlineMedium: base.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.15,
      ),
      headlineSmall: base.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.2,
      ),
      titleLarge: base.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
      titleMedium: base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      titleSmall: base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      bodyLarge: base.copyWith(fontSize: 16, height: 1.5),
      bodyMedium: secondary.copyWith(fontSize: 14.5, height: 1.45),
      bodySmall: secondary.copyWith(fontSize: 13, height: 1.4),
      labelLarge: base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
      labelMedium: secondary.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: secondary.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
      ),
    );
  }
}
