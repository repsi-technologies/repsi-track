import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/bike.dart';

/// The built-in picture of a kind of bike: a side view drawn in code, in
/// the REPSI line style (white frame, grey wheels, on black). Our own
/// drawings, so no image licence applies (ADR-026).
class BikeArt extends StatelessWidget {
  const BikeArt({super.key, required this.kind, this.width = 120});
  final BikeKind kind;
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${kind.label} drawing',
    image: true,
    child: CustomPaint(
      size: Size(width, width * 0.6),
      painter: BikePainter(kind),
    ),
  );
}

/// The rider's photo if there is one, else the drawing, in a fixed box.
class BikePicture extends StatelessWidget {
  const BikePicture({super.key, required this.bike, this.width = 120});
  final Bike bike;
  final double width;

  @override
  Widget build(BuildContext context) {
    final h = width * 0.6;
    final photo = bike.photo;
    return SizedBox(
      width: width,
      height: h,
      child: photo == null
          ? BikeArt(kind: bike.type, width: width)
          : ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Image.memory(
                photo,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) =>
                    BikeArt(kind: bike.type, width: width),
              ),
            ),
    );
  }
}

/// Shape of each kind, in a 200 × 120 box.
class _Geometry {
  const _Geometry({
    this.wheel = 30,
    this.tyre = 2.2,
    this.wheelbase = 112,
    this.bar = _Bar.drop,
    this.frame = _Frame.diamond,
    this.suspension = false,
    this.battery = false,
    this.disc = false,
    this.gears = true,
    this.rack = false,
    this.stabilisers = false,
    this.seatHigh = 1.0,
  });
  final double wheel;
  final double tyre;
  final double wheelbase;
  final _Bar bar;
  final _Frame frame;
  final bool suspension;
  final bool battery;
  final bool disc;
  final bool gears;
  final bool rack;
  final bool stabilisers;
  final double seatHigh;

  static _Geometry of(BikeKind k) => switch (k) {
    BikeKind.road => const _Geometry(),
    BikeKind.gravel => const _Geometry(tyre: 3.6, wheelbase: 116),
    BikeKind.mtb => const _Geometry(
      wheel: 31,
      tyre: 5.5,
      wheelbase: 118,
      bar: _Bar.riser,
      frame: _Frame.sloping,
      suspension: true,
      seatHigh: 0.9,
    ),
    BikeKind.hybrid => const _Geometry(
      tyre: 3.2,
      bar: _Bar.flat,
      frame: _Frame.sloping,
      rack: true,
    ),
    BikeKind.tt => const _Geometry(bar: _Bar.aero, disc: true, seatHigh: 1.05),
    BikeKind.ebike => const _Geometry(
      tyre: 4,
      wheelbase: 116,
      bar: _Bar.flat,
      frame: _Frame.stepThrough,
      battery: true,
      rack: true,
    ),
    BikeKind.fixie => const _Geometry(bar: _Bar.bullhorn, gears: false),
    BikeKind.folding => const _Geometry(
      wheel: 19,
      tyre: 2.6,
      wheelbase: 92,
      bar: _Bar.flat,
      frame: _Frame.folding,
    ),
    BikeKind.kids => const _Geometry(
      wheel: 20,
      tyre: 3.6,
      wheelbase: 84,
      bar: _Bar.riser,
      frame: _Frame.stepThrough,
      gears: false,
      stabilisers: true,
      seatHigh: 0.85,
    ),
    BikeKind.other => const _Geometry(tyre: 3, bar: _Bar.flat),
  };
}

enum _Bar { drop, flat, riser, aero, bullhorn }

enum _Frame { diamond, sloping, stepThrough, folding }

class BikePainter extends CustomPainter {
  BikePainter(this.kind);
  final BikeKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final g = _Geometry.of(kind);
    final s = size.width / 200;
    canvas.save();
    canvas.scale(s);

    final frame = Paint()
      ..color = AppColors.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final thin = Paint()
      ..color = AppColors.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final wheelPaint = Paint()
      ..color = AppColors.textMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = g.tyre
      ..strokeCap = StrokeCap.round;
    final spoke = Paint()
      ..color = AppColors.textMuted.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;

    final groundY = 112.0;
    final r = g.wheel + 8;
    final rear = Offset(100 - g.wheelbase / 2, groundY - r);
    final front = Offset(100 + g.wheelbase / 2, groundY - r);

    // Wheels.
    for (final c in [rear, front]) {
      canvas.drawCircle(c, r, wheelPaint);
      final solid = g.disc && c == rear;
      if (solid) {
        canvas.drawCircle(
          c,
          r - g.tyre,
          Paint()..color = AppColors.textMuted.withValues(alpha: 0.35),
        );
      } else {
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6;
          canvas.drawLine(
            c,
            c + Offset(math.cos(a), math.sin(a)) * (r - g.tyre),
            spoke,
          );
        }
      }
      canvas.drawCircle(c, 2.2, Paint()..color = AppColors.text);
    }
    if (g.stabilisers) {
      final small = rear + Offset(-6, r - 7);
      canvas.drawCircle(small, 7, wheelPaint..strokeWidth = 2);
      canvas.drawLine(rear, small, thin);
    }

    // Frame points.
    final bb = Offset(rear.dx + g.wheelbase * 0.42, rear.dy + r * 0.18);
    final seatTop = Offset(bb.dx - r * 0.38, bb.dy - r * 1.35 * g.seatHigh);
    final headTop = Offset(front.dx - r * 0.48, bb.dy - r * 1.32);
    final headLow = Offset(front.dx - r * 0.36, bb.dy - r * 0.86);
    final topJoin = switch (g.frame) {
      _Frame.diamond => seatTop,
      _Frame.sloping => Offset.lerp(seatTop, bb, 0.22)!,
      _Frame.stepThrough => Offset.lerp(seatTop, bb, 0.7)!,
      _Frame.folding => Offset.lerp(seatTop, bb, 0.45)!,
    };

    final path = Path();
    if (g.frame == _Frame.folding) {
      // One big main tube and a hinge.
      path
        ..moveTo(headLow.dx, headLow.dy)
        ..lineTo(bb.dx, bb.dy)
        ..moveTo(bb.dx, bb.dy)
        ..lineTo(seatTop.dx, seatTop.dy);
      canvas.drawCircle(Offset.lerp(headLow, bb, 0.5)!, 3.2, frame);
    } else if (g.frame == _Frame.stepThrough) {
      path
        ..moveTo(headLow.dx, headLow.dy)
        ..quadraticBezierTo(bb.dx + 8, bb.dy + 2, bb.dx, bb.dy)
        ..lineTo(seatTop.dx, seatTop.dy);
    } else {
      path
        ..moveTo(headTop.dx, headTop.dy)
        ..lineTo(topJoin.dx, topJoin.dy)
        ..moveTo(headLow.dx, headLow.dy)
        ..lineTo(bb.dx, bb.dy)
        ..lineTo(seatTop.dx, seatTop.dy);
    }
    // Stays.
    path
      ..moveTo(bb.dx, bb.dy)
      ..lineTo(rear.dx, rear.dy)
      ..lineTo(
        Offset.lerp(seatTop, bb, 0.12)!.dx,
        Offset.lerp(seatTop, bb, 0.12)!.dy,
      );
    // Head tube and fork.
    path
      ..moveTo(headTop.dx, headTop.dy)
      ..lineTo(headLow.dx, headLow.dy)
      ..lineTo(front.dx, front.dy);
    canvas.drawPath(path, frame);

    if (g.suspension) {
      final mid = Offset.lerp(headLow, front, 0.45)!;
      canvas.drawLine(
        headLow,
        mid,
        Paint()
          ..color = AppColors.text
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    }
    if (g.battery) {
      final a = Offset.lerp(headLow, bb, 0.2)!;
      final b = Offset.lerp(headLow, bb, 0.78)!;
      canvas.drawLine(
        a + const Offset(0, 4),
        b + const Offset(0, 4),
        Paint()
          ..color = AppColors.textMuted
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
    }
    if (g.rack) {
      final top = Offset(rear.dx + 4, seatTop.dy + r * 0.35);
      canvas.drawLine(top, top + const Offset(26, 0), thin);
      canvas.drawLine(top, rear, thin);
    }

    // Saddle and seatpost.
    final saddle = seatTop + Offset(-r * 0.08, -r * 0.22);
    canvas.drawLine(seatTop, saddle, thin);
    canvas.drawLine(
      saddle + const Offset(-9, 0),
      saddle + const Offset(8, -1),
      frame..strokeWidth = 4,
    );
    frame.strokeWidth = 3.4;

    // Stem and handlebar.
    final stem = headTop + Offset(r * 0.06, -r * 0.14);
    canvas.drawLine(headTop, stem, thin);
    final bar = Path()..moveTo(stem.dx, stem.dy);
    switch (g.bar) {
      case _Bar.drop:
        bar
          ..lineTo(stem.dx + 9, stem.dy)
          ..quadraticBezierTo(
            stem.dx + 16,
            stem.dy + 6,
            stem.dx + 9,
            stem.dy + 12,
          )
          ..lineTo(stem.dx + 5, stem.dy + 12);
      case _Bar.flat:
        bar.lineTo(stem.dx + 3, stem.dy - 2);
        canvas.drawLine(
          stem + const Offset(-2, -2),
          stem + const Offset(6, -2),
          frame,
        );
      case _Bar.riser:
        bar
          ..lineTo(stem.dx + 2, stem.dy - 7)
          ..lineTo(stem.dx - 5, stem.dy - 9);
      case _Bar.aero:
        bar
          ..lineTo(stem.dx + 18, stem.dy - 1)
          ..moveTo(stem.dx + 2, stem.dy + 1)
          ..lineTo(stem.dx + 4, stem.dy + 7);
      case _Bar.bullhorn:
        bar
          ..lineTo(stem.dx + 8, stem.dy)
          ..quadraticBezierTo(stem.dx + 13, stem.dy, stem.dx + 15, stem.dy - 6);
    }
    canvas.drawPath(bar, frame);

    // Cranks and chain.
    canvas.drawCircle(bb, g.gears ? 6 : 5, thin);
    canvas.drawLine(bb, bb + Offset(6, r * 0.32), thin);
    final chain = Paint()
      ..color = AppColors.textMuted
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      bb + const Offset(0, -6),
      rear + const Offset(0, -4),
      chain,
    );
    canvas.drawLine(bb + const Offset(0, 6), rear + const Offset(0, 4), chain);
    if (g.gears) canvas.drawCircle(rear, 5, chain);

    canvas.restore();
  }

  @override
  bool shouldRepaint(BikePainter old) => old.kind != kind;
}
