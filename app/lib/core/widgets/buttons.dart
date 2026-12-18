import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The one main action on a screen: solid white, full width.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.height = AppSpacing.buttonHeight,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final big = height > AppSpacing.buttonHeight;
    return Semantics(
      label: loading ? '$label, please wait' : label,
      button: true,
      enabled: onPressed != null && !loading,
      excludeSemantics: true,
      onTap: loading ? null : onPressed,
      child: FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: Size.fromHeight(height),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          textStyle: big ? AppTypography.button.copyWith(fontSize: 32) : null,
          // Keeps its solid look while waiting.
          disabledBackgroundColor: loading ? AppColors.text : null,
        ),
        onPressed: loading ? null : onPressed,
        child: loading
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: AppColors.ink,
                ),
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: big ? 32 : 22),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Text(label),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Outlined secondary action.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = AppSpacing.buttonHeight,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(
      minimumSize: Size.fromHeight(height),
    );
    return icon == null
        ? OutlinedButton(style: style, onPressed: onPressed, child: Text(label))
        : OutlinedButton.icon(
            style: style,
            onPressed: onPressed,
            icon: Icon(icon, size: 20),
            label: Text(label),
          );
  }
}

/// Solid square button that floats on the map.
class MapButton extends StatelessWidget {
  const MapButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color = AppColors.text,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(AppSpacing.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: AppSpacing.minTouchTarget,
          child: Icon(icon, color: color),
        ),
      ),
    ),
  );
}
