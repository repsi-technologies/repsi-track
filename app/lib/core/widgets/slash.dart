import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The slash cut from the REPSI "R". Marks "now": the open tab, the current
/// step, a ride that is being recorded.
class SlashMark extends StatelessWidget {
  const SlashMark({super.key, this.height = 14, this.color = AppColors.flame});
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: height * 1.5,
    height: height,
    child: DecoratedBox(
      decoration: ShapeDecoration(color: color, shape: const SlashBorder()),
    ),
  );
}

/// The slash outline, filling the rectangle it is given.
class SlashBorder extends ShapeBorder {
  const SlashBorder();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) {
    final lean = (r.height * 0.86).clamp(0.0, r.width * 0.7);
    return Path()
      ..moveTo(r.left, r.top)
      ..lineTo(r.right - lean, r.top)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.left + lean, r.bottom)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

/// Bottom-bar indicator: a small slash above the selected icon.
class SlashTabIndicator extends SlashBorder {
  const SlashTabIndicator();

  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) =>
      super.getOuterPath(
        Rect.fromCenter(
          center: Offset(r.center.dx, r.top - 5),
          width: 18,
          height: 6,
        ),
      );
}
