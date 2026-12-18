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

/// An edge-to-edge photo that runs into the black page at [fadeEnd], so text
/// placed there stays readable.
class PhotoBackdrop extends StatelessWidget {
  const PhotoBackdrop({
    super.key,
    required this.asset,
    this.alignment = Alignment.center,
    this.fadeEnd = Alignment.bottomCenter,
    this.fadeStart = 0.45,
  });

  final String asset;
  final Alignment alignment;
  final Alignment fadeEnd;

  /// Where the fade begins, from 0 (far edge) to 1 ([fadeEnd]).
  final double fadeStart;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        asset,
        fit: BoxFit.cover,
        alignment: alignment,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.surface),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: -fadeEnd,
            end: fadeEnd,
            colors: const [
              Color(0x66000000),
              Color(0x00000000),
              Color(0x00000000),
              AppColors.ink,
              AppColors.ink,
            ],
            stops: [0, 0.22, fadeStart, 0.97, 1],
          ),
        ),
      ),
    ],
  );
}
