import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Two families, two jobs, both bundled so they work offline:
/// Sofia Sans Extra Condensed for headlines, numbers and buttons; IBM Plex
/// Sans for everything you read. Numbers use tabular figures so they don't
/// jitter while riding.
abstract final class AppTypography {
  static const String family = 'IBMPlexSans';
  static const String displayFamily = 'SofiaSansExtraCondensed';
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static const TextStyle _heavy = TextStyle(
    fontFamily: displayFamily,
    fontWeight: FontWeight.w900,
    fontVariations: [FontVariation('wght', 900)],
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: 0,
    color: AppColors.text,
  );
  static const TextStyle _strong = TextStyle(
    fontFamily: displayFamily,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation('wght', 800)],
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: 0,
    color: AppColors.text,
  );

  /// One per screen at most, set in capitals ("RIDES").
  static final TextStyle hero = _heavy.copyWith(fontSize: 72, height: 0.84);

  /// The number a rider reads at arm's length.
  static final TextStyle metricXL = _heavy.copyWith(
    fontSize: 136,
    height: 0.78,
    letterSpacing: -2,
    fontFeatures: tabular,
  );
  static final TextStyle metricL = _heavy.copyWith(
    fontSize: 60,
    height: 0.9,
    letterSpacing: -0.5,
    fontFeatures: tabular,
  );
  static final TextStyle metricM = _strong.copyWith(
    fontSize: 34,
    height: 1,
    fontFeatures: tabular,
  );

  /// Names a number or a group of fields.
  static const TextStyle label = TextStyle(
    fontFamily: family,
    fontSize: 13,
    height: 1.3,
    letterSpacing: 0,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );

  static final TextStyle button = _strong.copyWith(
    fontSize: 23,
    height: 1.1,
    letterSpacing: 0.2,
  );

  static TextTheme textTheme() {
    // Zero tracking on purpose: Material's defaults are too loose for Plex.
    const base = TextStyle(
      fontFamily: family,
      letterSpacing: 0,
      color: AppColors.text,
    );
    const secondary = TextStyle(
      fontFamily: family,
      letterSpacing: 0,
      color: AppColors.textSecondary,
    );
    return TextTheme(
      displayLarge: hero,
      displaySmall: _heavy.copyWith(fontSize: 54, height: 0.88),
      headlineMedium: _heavy.copyWith(fontSize: 44, height: 0.92),
      headlineSmall: _strong.copyWith(fontSize: 36, height: 0.96),
      titleLarge: _strong.copyWith(fontSize: 28, height: 1.05),
      titleMedium: _strong.copyWith(fontSize: 26, height: 1.1),
      titleSmall: base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      bodyLarge: base.copyWith(fontSize: 17, height: 1.45),
      bodyMedium: secondary.copyWith(fontSize: 15, height: 1.45),
      bodySmall: secondary.copyWith(fontSize: 13.5, height: 1.4),
      labelLarge: base.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      labelMedium: secondary.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: secondary.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}
