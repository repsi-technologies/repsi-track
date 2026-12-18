import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/slash.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

export 'app_colors.dart';
export 'app_spacing.dart';
export 'app_typography.dart';

/// REPSI TRACK is dark only: riders use it outdoors, often at dawn or dusk,
/// with the map and the numbers as the hero. See [AppColors] for how the one
/// accent is used.
abstract final class AppTheme {
  static ThemeData dark() {
    final text = AppTypography.textTheme();
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radius),
    );
    OutlineInputBorder inputBorder(Color c, [double w = 1.5]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          borderSide: BorderSide(color: c, width: w),
        );
    WidgetStateProperty<Color> selected(Color on, Color off) =>
        WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? on : off,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: AppTypography.family,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      // Every Material role maps to black, white or grey, so no stray
      // teal/purple appears.
      colorScheme: const ColorScheme.dark(
        primary: AppColors.text,
        onPrimary: AppColors.ink,
        primaryContainer: AppColors.surfaceHigh,
        onPrimaryContainer: AppColors.text,
        secondary: AppColors.text,
        onSecondary: AppColors.ink,
        secondaryContainer: AppColors.surfaceHigh,
        onSecondaryContainer: AppColors.text,
        tertiary: AppColors.flame,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.textSecondary,
        surfaceContainerLowest: AppColors.ink,
        surfaceContainerLow: AppColors.surface,
        surfaceContainer: AppColors.surface,
        surfaceContainerHigh: AppColors.surfaceRaised,
        surfaceContainerHighest: AppColors.surfaceHigh,
        outline: AppColors.borderStrong,
        outlineVariant: AppColors.border,
        error: AppColors.danger,
        onError: AppColors.ink,
      ),
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: AppSpacing.page,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: AppColors.background,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.text,
          foregroundColor: AppColors.ink,
          disabledBackgroundColor: AppColors.surfaceHigh,
          disabledForegroundColor: AppColors.textMuted,
          minimumSize: const Size(64, AppSpacing.minTouchTarget),
          textStyle: AppTypography.button,
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.text,
          minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
          side: const BorderSide(color: AppColors.borderStrong, width: 1.5),
          textStyle: AppTypography.button,
          shape: shape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.text,
          minimumSize: const Size(
            AppSpacing.minTouchTarget,
            AppSpacing.minTouchTarget,
          ),
          textStyle: text.labelLarge,
          shape: shape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceRaised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        hintStyle: text.bodyLarge?.copyWith(color: AppColors.textMuted),
        labelStyle: text.bodyMedium,
        floatingLabelStyle: const TextStyle(color: AppColors.textSecondary),
        prefixIconColor: AppColors.textMuted,
        border: inputBorder(Colors.transparent),
        enabledBorder: inputBorder(Colors.transparent),
        focusedBorder: inputBorder(AppColors.text),
        errorBorder: inputBorder(AppColors.danger),
        focusedErrorBorder: inputBorder(AppColors.danger, 2),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.ink,
        indicatorColor: AppColors.flame,
        indicatorShape: const SlashTabIndicator(),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: Colors.transparent,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: AppTypography.family,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.selected)
                ? AppColors.text
                : AppColors.textMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? AppColors.text
                : AppColors.textMuted,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: selected(AppColors.ink, AppColors.textSecondary),
        trackColor: selected(AppColors.text, AppColors.surfaceHigh),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      chipTheme: ChipThemeData(
        color: selected(AppColors.text, AppColors.surfaceRaised),
        side: BorderSide.none,
        labelStyle: text.labelLarge?.copyWith(
          color: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? AppColors.ink
                : AppColors.text,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        shape: shape,
        showCheckmark: false,
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.text,
        thumbColor: AppColors.text,
        inactiveTrackColor: AppColors.surfaceHigh,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.text,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.text,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall,
        contentPadding: EdgeInsets.zero,
        horizontalTitleGap: 16,
        minVerticalPadding: 14,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.borderStrong,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusSheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surfaceRaised,
        shape: shape,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.text,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: AppColors.ink,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: AppColors.ink,
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: selected(AppColors.text, Colors.transparent),
          foregroundColor: selected(AppColors.ink, AppColors.text),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.borderStrong, width: 1.5),
          ),
          shape: WidgetStatePropertyAll(shape),
        ),
      ),
    );
  }
}
