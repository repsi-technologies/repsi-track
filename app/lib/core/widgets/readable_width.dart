import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Keeps a whole page (title bar included) at a comfortable width on tablets
/// and desktop browsers. Phones are narrower than this, so nothing changes.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child});
  final Widget child;

  static const double max = 760;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.background,
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: max),
        child: child,
      ),
    ),
  );
}
