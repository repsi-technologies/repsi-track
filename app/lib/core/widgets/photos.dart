import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Cycling photos bundled in `assets/images/` (Unsplash License: free to use,
/// including commercially). Photographers are credited in About → Photos.
abstract final class RidePhotos {
  static const sunset = 'assets/images/ride_sunset.jpg';
  static const golden = 'assets/images/ride_golden.jpg';
  static const group = 'assets/images/ride_group.jpg';
  static const cliff = 'assets/images/ride_cliff.jpg';
  static const fog = 'assets/images/ride_fog.jpg';
  static const pov = 'assets/images/ride_pov.jpg';

  static const credits =
      'Hannah Carr, Oleg Kukharuk, Ken So, Paul Green and Luca J on Unsplash';
}

/// A photo that fades into the dark background — headers and side panels.
class PhotoBackdrop extends StatelessWidget {
  const PhotoBackdrop({
    super.key,
    required this.asset,
    this.alignment = Alignment.center,
    this.fadeEnd = Alignment.bottomCenter,
  });

  final String asset;
  final Alignment alignment;

  /// Edge that fades fully into [AppColors.ink].
  final Alignment fadeEnd;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        asset,
        fit: BoxFit.cover,
        alignment: alignment,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.ink),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: -fadeEnd,
            end: fadeEnd,
            colors: [
              AppColors.ink.withValues(alpha: 0.25),
              AppColors.ink.withValues(alpha: 0.45),
              AppColors.ink,
            ],
            stops: const [0, 0.55, 1],
          ),
        ),
      ),
    ],
  );
}

/// Rounded photo card with an orange wash so white text stays readable.
class PhotoCard extends StatelessWidget {
  const PhotoCard({
    super.key,
    required this.asset,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.alignment = Alignment.center,
  });

  final String asset;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.radiusCard);
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: alignment,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    AppColors.flameDeep.withValues(alpha: 0.92),
                    AppColors.flame.withValues(alpha: 0.62),
                    AppColors.flame.withValues(alpha: 0.25),
                  ],
                ),
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded photo with an icon badge, used by intro pages and empty states.
class PhotoBadge extends StatelessWidget {
  const PhotoBadge({
    super.key,
    required this.asset,
    required this.icon,
    this.height = 150,
    this.width,
    this.alignment = Alignment.center,
  });

  final String asset;
  final IconData icon;
  final double height;
  final double? width;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height + 22,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          bottom: 22,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: PhotoBackdrop(asset: asset, alignment: alignment),
          ),
        ),
        Positioned(
          left: 18,
          bottom: 0,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: AppColors.energyGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: AppColors.ink, width: 3),
              boxShadow: [
                BoxShadow(
                  color: AppColors.flame.withValues(alpha: 0.4),
                  blurRadius: 20,
                ),
              ],
            ),
            child: Icon(icon, size: 26, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}
