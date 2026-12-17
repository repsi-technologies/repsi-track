import 'package:flutter/material.dart';

/// REPSI wordmark (white letters + flame slash), from the REPSI brand assets.
class RepsiLogo extends StatelessWidget {
  const RepsiLogo({super.key, this.height = 32});
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'REPSI',
    image: true,
    child: Image.asset(
      'assets/brand/repsi_logo_white.png',
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    ),
  );
}

/// The "R" mark: white body + flame slash layered, for dark backgrounds.
class RepsiMark extends StatelessWidget {
  const RepsiMark({super.key, this.size = 56});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'REPSI',
    image: true,
    child: SizedBox(
      width: size * 495 / 382,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/brand/repsi_r_white.png', fit: BoxFit.contain),
          Image.asset('assets/brand/repsi_r_slash.png', fit: BoxFit.contain),
        ],
      ),
    ),
  );
}
