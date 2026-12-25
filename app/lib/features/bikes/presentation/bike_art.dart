import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/bike.dart';
import 'bike_geometry.dart';

/// The built-in picture of a kind of bike: a shaded side view drawn in code
/// from real frame measurements ([BikeGeometry]), in neutral paint on black.
/// Our own drawings, so no image licence applies (ADR-026).
class BikeArt extends StatelessWidget {
  const BikeArt({super.key, required this.kind, this.width = 120});
  final BikeKind kind;
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${kind.label} drawing',
    image: true,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(width, width * 0.6),
        painter: BikePainter(kind),
      ),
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

class BikePainter extends CustomPainter {
  BikePainter(this.kind);
  final BikeKind kind;

  @override
  void paint(Canvas canvas, Size size) =>
      _BikeDrawing(canvas, size, BikeGeometry.of(kind)).draw();

  @override
  bool shouldRepaint(BikePainter old) => old.kind != kind;
}

/// One drawing. Works in millimetres with y down (the canvas way); the ground
/// is y = 0, so everything on the bike has a negative y.
class _BikeDrawing {
  _BikeDrawing(this.c, this.size, this.g);
  final Canvas c;
  final Size size;
  final BikeGeometry g;

  // Materials. Black parts are dark grey, or they would vanish on black.
  static const _rubber = Color(0xFF2B2D30);
  static const _black = Color(0xFF3C3F44);
  static const _alloy = Color(0xFFB4B9BF);
  static const _steel = Color(0xFF8A9097);

  static Offset _flip(Offset p) => Offset(p.dx, -p.dy);

  late final bb = _flip(g.bb);
  late final rear = _flip(g.rear);
  late final front = _flip(g.front);
  late final headTop = _flip(g.headTop);
  late final headLow = _flip(g.headLow);
  late final seatTop = _flip(g.seatTop);
  late final saddle = _flip(g.saddleTop);
  late final steer = _flip(g.steer);
  late final seat = _flip(g.seat);
  late final ahead = _flip(g.ahead);

  /// Where the stem holds the bar.
  late final Offset clamp = switch (g.frame) {
    BikeFrame.folding => headTop - steer * 400 + ahead * 10,
    _ => headTop - steer * 42 + ahead * (g.bar == BikeBar.riser ? 50 : 92),
  };

  void draw() {
    final left = rear.dx - g.wheelR - 25;
    final right = front.dx + g.wheelR + 25;
    final top = math.min(saddle.dy, clamp.dy) - 70;
    // Fit the box; small bikes stay a little smaller than big ones.
    final wide = [right - left, (45 - top) / 0.6, 1520.0].reduce(math.max);
    final s = size.width / wide;
    c
      ..save()
      ..translate(size.width / 2, size.height)
      ..scale(s)
      ..translate(-(left + right) / 2, -40);

    _groundShadow();
    _wheel(rear, back: true);
    _wheel(front, back: false);
    if (g.stabilisers) _stabiliser();
    if (g.mudguards) _mudguards();
    _crankArm(-1);
    _fork();
    _stays();
    if (g.rack) _rack();
    _mainFrame();
    if (g.bottles > 0) _bottles();
    _saddleAndPost();
    _cockpit();
    _drivetrain();
    c.restore();
  }

  // ---- paint -------------------------------------------------------------

  static Color _dark(Color k, double f) => Color.lerp(k, Colors.black, f)!;
  static Color _light(Color k, double f) => Color.lerp(k, Colors.white, f)!;

  static Paint _fill(Color k) => Paint()
    ..color = k
    ..isAntiAlias = true;

  static Paint _line(Color k, double w, {StrokeCap cap = StrokeCap.round}) =>
      Paint()
        ..color = k
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = cap
        ..strokeJoin = StrokeJoin.round;

  /// A round tube from [a] to [b]: a bright line where the light from above
  /// falls, dark along the underside.
  void _tube(Offset a, Offset b, double wa, double wb, Color k) {
    final d = b - a;
    if (d.distance == 0) return;
    var n = Offset(-d.dy, d.dx) / d.distance;
    // n points to the lit side: up, or forward on an upright tube.
    if (n.dy > 0.05 || (n.dy.abs() <= 0.05 && n.dx < 0)) n = -n;
    final w = math.max(wa, wb) / 2;
    final mid = Offset.lerp(a, b, 0.5)!;
    final shade = Paint()
      ..shader = ui.Gradient.linear(
        mid + n * w,
        mid - n * w,
        [_dark(k, 0.28), _light(k, 0.45), k, _dark(k, 0.35), _dark(k, 0.68)],
        const [0, 0.2, 0.45, 0.75, 1],
      );
    c
      ..drawPath(
        Path()..addPolygon([
          a + n * (wa / 2),
          b + n * (wb / 2),
          b - n * (wb / 2),
          a - n * (wa / 2),
        ], true),
        shade,
      )
      ..drawCircle(a, wa / 2, shade)
      ..drawCircle(b, wb / 2, shade);
  }

  /// A bent round bar.
  void _pipe(Path p, double w, Color k) {
    c
      ..drawPath(p, _line(_dark(k, 0.55), w))
      ..drawPath(p, _line(k, w * 0.72))
      ..drawPath(
        p.shift(Offset(0, -w * 0.16)),
        _line(_light(k, 0.4), w * 0.22),
      );
  }

  // ---- wheels ------------------------------------------------------------

  void _groundShadow() {
    for (final x in [rear.dx, front.dx]) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(x, 6),
          width: g.wheelR * 1.1,
          height: 26,
        ),
        Paint()
          ..color = const Color(0x40FFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }
  }

  void _wheel(Offset at, {required bool back}) {
    final tyreMid = g.wheelR - g.tyre / 2;
    final rimOut = g.wheelR - g.tyre;
    final disc = back && g.discWheel;
    final rim = disc ? 16.0 : g.rim;
    final rimIn = rimOut - rim;
    final ring = Rect.fromCircle(center: at, radius: g.wheelR);
    // Light comes from above and a little from the front.
    Paint swept(List<Color> k, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: k,
      ).createShader(ring);

    if (disc) {
      c.drawCircle(
        at,
        rimOut,
        Paint()
          ..shader = SweepGradient(
            colors: [
              for (var i = 0; i < 4; i++) ...const [
                Color(0xFF26282B),
                Color(0xFF5A5E64),
              ],
              const Color(0xFF26282B),
            ],
            transform: const GradientRotation(-0.5),
          ).createShader(ring),
      );
      c.drawCircle(at, rimOut * 0.93, _line(const Color(0x33FFFFFF), 4));
    } else {
      _spokes(at, rimIn);
    }

    // Tyre: casing, side wall, tread edge.
    if (g.knobs) {
      const step = math.pi / 44;
      for (var a = 0.0; a < 2 * math.pi - 0.01; a += step) {
        final u = Offset(math.cos(a), math.sin(a));
        c.drawLine(
          at + u * (g.wheelR - 6),
          at + u * (g.wheelR + 5),
          _line(_rubber, 13, cap: StrokeCap.butt),
        );
      }
    }
    c.drawCircle(
      at,
      tyreMid,
      swept([_light(_rubber, 0.22), _rubber, _dark(_rubber, 0.35)], g.tyre),
    );
    final wall = g.sidewall;
    if (wall != null) {
      c.drawCircle(
        at,
        rimOut + g.tyre * 0.24,
        swept([_light(wall, 0.2), wall, _dark(wall, 0.4)], g.tyre * 0.48),
      );
    }
    c.drawCircle(at, g.wheelR - 2, _line(const Color(0x55FFFFFF), 3));

    // Rim.
    final deep = rim > 35;
    final k = deep ? const Color(0xFF50545A) : _alloy;
    c
      ..drawCircle(
        at,
        rimOut - rim / 2,
        swept([_light(k, 0.35), k, _dark(k, 0.45)], rim),
      )
      ..drawCircle(at, rimOut, _line(const Color(0xCC000000), 5))
      ..drawCircle(at, rimOut - 5, _line(_light(k, deep ? 0.4 : 0.5), 4))
      ..drawCircle(at, rimIn, _line(_light(k, 0.25), 3));

    // Brake disc and hub.
    if (g.discBrakes) {
      c
        ..drawCircle(at, 74, _line(_steel, 15))
        ..drawCircle(at, 74, _line(_dark(_steel, 0.5), 3));
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + 0.2;
        c.drawLine(
          at,
          at + Offset(math.cos(a), math.sin(a)) * 68,
          _line(_steel, 6),
        );
      }
    }
    c
      ..drawCircle(at, back ? 27 : 20, _fill(_black))
      ..drawCircle(at, back ? 27 : 20, _line(_steel, 4))
      ..drawCircle(at, 8, _fill(_light(_alloy, 0.4)));
  }

  /// Crossed spokes, as wheels are really laced: pairs leave the hub sideways
  /// in opposite directions.
  void _spokes(Offset at, double r) {
    final n = g.wheelR < 250 ? 20 : (g.rim > 40 ? 20 : 28);
    const flange = 24.0;
    final paint = _line(const Color(0x99C9CED4), 3.4, cap: StrokeCap.butt);
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final hub = a + (i.isEven ? 1.25 : -1.25);
      c.drawLine(
        at + Offset(math.cos(hub), math.sin(hub)) * flange,
        at + Offset(math.cos(a), math.sin(a)) * (r + 2),
        paint,
      );
    }
  }

  void _stabiliser() {
    final at = Offset(rear.dx - 25, -62);
    _tube(rear, at, 14, 14, _steel);
    c
      ..drawCircle(at, 50, _line(_rubber, 24))
      ..drawCircle(at, 61, _line(const Color(0x44FFFFFF), 3))
      ..drawCircle(at, 36, _fill(_alloy))
      ..drawCircle(at, 10, _fill(_black));
  }

  void _mudguards() {
    final r = g.wheelR + 16;
    void arc(Offset at, double from, double sweep) => _pipe(
      Path()..addArc(Rect.fromCircle(center: at, radius: r), from, sweep),
      13,
      _black,
    );
    arc(rear, math.pi * 0.93, math.pi * 0.83);
    arc(front, math.pi * 1.12, math.pi * 0.55);
    final stay = _line(_steel, 5);
    for (final (at, a) in [(rear, math.pi * 1.0), (front, math.pi * 1.16)]) {
      c.drawLine(at, at + Offset(math.cos(a), math.sin(a)) * r, stay);
    }
  }

  // ---- frame -------------------------------------------------------------

  void _fork() {
    final crown = headLow + steer * 12;
    if (g.suspension) {
      final axis = ahead * g.rake;
      final top = crown + axis * 0.55;
      final split = Offset.lerp(top, front, 0.42)!;
      _tube(top, split, 34, 34, const Color(0xFFC9CDD2));
      _tube(split, front + ahead * -4, 50, 40, _black);
      c.drawLine(
        split - ahead * 25,
        split + ahead * 25,
        _line(_light(_black, 0.3), 9),
      );
      _tube(crown - ahead * 14, top + ahead * 14, 40, 40, _black);
      return;
    }
    // Rigid blades taper to the axle.
    final wide = g.bar == BikeBar.aero ? 52.0 : g.tube * 0.92;
    _tube(crown, front, wide, 19, g.paint);
    if (g.discBrakes) {
      final at = Offset.lerp(front, crown, 0.2)! - ahead * 20;
      _tube(at, at + steer * 38, 26, 26, _black);
    }
  }

  void _stays() {
    final k = _dark(g.paint, 0.12);
    final small = g.wheelR < 250;
    final up = switch (g.frame) {
      BikeFrame.diamond => seatTop - seat * (g.topTubeDrop + 12),
      _ => seatTop - seat * 45,
    };
    _tube(rear, up, 15, g.bar == BikeBar.aero ? 34 : 20, k);
    _tube(rear, bb, 20, small ? 26 : 30, k);
    c
      ..drawCircle(rear, 21, _fill(_dark(g.paint, 0.3)))
      ..drawCircle(rear, 9, _fill(_alloy));
  }

  void _mainFrame() {
    final k = g.paint;
    final t = g.tube;
    final aero = g.bar == BikeBar.aero;
    // Joints lie on the head tube, the down tube low and the top tube high.
    final downAt = headLow - steer * (t * 0.55);
    final topAt = headTop + steer * (t * 0.45);
    final topBack = seatTop - seat * g.topTubeDrop;

    _tube(bb, seatTop, t * (aero ? 1.0 : 0.95), aero ? t * 0.9 : t * 0.86, k);
    switch (g.frame) {
      case BikeFrame.diamond:
        _tube(downAt, bb, t * 1.05, t * 1.18, k);
        _tube(topAt, topBack, t * 0.94, t * 0.74, k);
      case BikeFrame.stepThrough:
        final low = seatTop - seat * (g.seatTube * 0.52);
        _tube(topAt + steer * 25, low, t * 0.85, t * 0.72, k);
        _tube(downAt, bb, t * 1.5, t * 1.6, k);
      case BikeFrame.folding:
        final a = Offset.lerp(headTop, headLow, 0.55)!;
        final b = bb + seat * 95;
        _tube(a, b, t, t * 1.12, k);
        // The hinge.
        final h = Offset.lerp(a, b, 0.42)!;
        final d = (b - a) / (b - a).distance;
        final n = Offset(-d.dy, d.dx);
        c
          ..drawLine(h - n * 36, h + n * 36, _line(_black, 22))
          ..drawLine(h - n * 28, h + n * 28, _line(_steel, 4));
        _tube(h + n * 26, h + n * 26 + d * 62, 11, 9, _alloy);
    }
    if (g.battery) {
      final d = bb - downAt;
      _tube(downAt + d * 0.17, downAt + d * 0.8, t * 1.12, t * 1.12, _black);
      c.drawCircle(downAt + d * 0.24, 7, _fill(_light(_alloy, 0.5)));
    }
    // Head tube with its bearings.
    _tube(headTop, headLow, t * 1.12, t * 1.22, k);
    for (final p in [headTop - steer * 6, headLow + steer * 6]) {
      c.drawLine(p - ahead * t * 0.5, p + ahead * t * 0.5, _line(_black, 9));
    }
    // Seat clamp.
    c.drawLine(
      seatTop - ahead * t * 0.42,
      seatTop + ahead * t * 0.42,
      _line(_black, 13),
    );
  }

  void _bottles() {
    void bottle(Offset from, Offset to, Offset out, double at) {
      final d = (to - from) / (to - from).distance;
      final base = from + (to - from) * at + out * (g.tube * 0.55 + 36);
      final top = base - d * 150;
      _tube(base, top, 66, 66, const Color(0xFF6C7178));
      _tube(top - d * 18, top - d * 30, 46, 40, _black);
      c
        ..drawLine(top - d * 44, top - d * 58, _line(_alloy, 20))
        ..drawLine(
          base - d * 55 - out * 34,
          base - d * 55 + out * 32,
          _line(_black, 10),
        );
    }

    final down = headLow - steer * (g.tube * 0.55);
    var n = Offset((bb - down).dy, -(bb - down).dx) / (bb - down).distance;
    if (n.dy > 0) n = -n;
    bottle(down, bb, n, 0.72);
    if (g.bottles > 1) bottle(seatTop, bb, ahead, 0.74);
  }

  void _rack() {
    final y = rear.dy - g.wheelR - 48;
    final a = Offset(rear.dx - 150, y);
    final b = Offset(rear.dx + 170, y);
    _tube(
      rear + const Offset(-6, -12),
      Offset(rear.dx - 55, y),
      11,
      11,
      _black,
    );
    _tube(rear + const Offset(4, -12), Offset(rear.dx + 60, y), 11, 11, _black);
    _tube(b, seatTop - seat * 70, 10, 10, _black);
    _tube(a, b, 15, 15, _black);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(a.dx - 16, y - 2, 13, 34),
        const Radius.circular(4),
      ),
      _fill(const Color(0xFF9A3A3A)),
    );
  }

  // ---- contact points ----------------------------------------------------

  void _saddleAndPost() {
    final post = saddle - seat * 48;
    final aero = g.bar == BikeBar.aero;
    _tube(
      seatTop,
      post,
      aero ? 44 : 28,
      aero ? 40 : 27,
      g.frame == BikeFrame.folding ? _alloy : _black,
    );
    final f = g.wheelR < 250 && g.stabilisers ? 0.8 : 1.0;
    final o = saddle;
    Offset p(double x, double y) => o + Offset(x * f, y * f);
    // Rails.
    c.drawPath(
      Path()
        ..moveTo(p(-88, 12).dx, p(-88, 12).dy)
        ..lineTo(p(-40, 34).dx, p(-40, 34).dy)
        ..lineTo(p(45, 34).dx, p(45, 34).dy)
        ..lineTo(p(92, 12).dx, p(92, 12).dy),
      _line(_steel, 8),
    );
    c.drawLine(p(-22, 38), p(26, 38), _line(_black, 20));
    final comfy = g.bar == BikeBar.flat || g.stabilisers;
    final thick = comfy ? 44.0 : 27.0;
    final shell = Path()
      ..moveTo(p(-138, -14).dx, p(-138, -14).dy)
      ..cubicTo(
        p(-90, -16).dx,
        p(-90, -16).dy,
        p(-50, 2).dx,
        p(-50, 2).dy,
        p(20, -3).dx,
        p(20, -3).dy,
      )
      ..cubicTo(
        p(75, -6).dx,
        p(75, -6).dy,
        p(120, -8).dx,
        p(120, -8).dy,
        p(142, 4).dx,
        p(142, 4).dy,
      )
      ..cubicTo(
        p(146, 16).dx,
        p(146, 16).dy,
        p(120, 18).dx,
        p(120, 18).dy,
        p(60, 17).dx,
        p(60, 17).dy,
      )
      ..cubicTo(
        p(0, 18).dx,
        p(0, 18).dy,
        p(-60, thick).dx,
        p(-60, thick).dy,
        p(-118, thick - 6).dx,
        p(-118, thick - 6).dy,
      )
      ..cubicTo(
        p(-150, 20).dx,
        p(-150, 20).dy,
        p(-152, -8).dx,
        p(-152, -8).dy,
        p(-138, -14).dx,
        p(-138, -14).dy,
      );
    c.drawPath(
      shell,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_light(_black, 0.38), _black, _dark(_black, 0.45)],
        ).createShader(shell.getBounds()),
    );
  }

  void _cockpit() {
    final folding = g.frame == BikeFrame.folding;
    // Spacers and stem.
    if (folding) {
      _tube(headTop, headTop - steer * 400, 40, 32, _alloy);
      c.drawCircle(headTop - steer * 30, 24, _fill(_black));
    } else {
      final top = headTop - steer * 42;
      _tube(headTop, top - steer * 8, 34, 34, _black);
      _tube(top, clamp, 36, 32, _black);
    }
    final o = clamp;
    Path path(List<double> v) {
      final p = Path()..moveTo(o.dx + v[0], o.dy + v[1]);
      for (var i = 2; i < v.length; i += 6) {
        p.cubicTo(
          o.dx + v[i],
          o.dy + v[i + 1],
          o.dx + v[i + 2],
          o.dy + v[i + 3],
          o.dx + v[i + 4],
          o.dy + v[i + 5],
        );
      }
      return p;
    }

    switch (g.bar) {
      case BikeBar.drop:
        // Tops run forward to the hoods, then the drops curl back.
        _pipe(
          path([
            0, 0, 25, 0, 45, 0, 70, 4, //
            112, 10, 112, 62, 88, 98,
            70, 126, 30, 132, -22, 130,
          ]),
          31,
          _black,
        );
        // Hood and brake lever.
        _pipe(path([98, 26, 122, 54, 138, 86, 118, 132]), 12, _alloy);
        final hood = Path()
          ..moveTo(o.dx + 52, o.dy - 13)
          ..cubicTo(
            o.dx + 80,
            o.dy - 15,
            o.dx + 98,
            o.dy - 18,
            o.dx + 112,
            o.dy - 34,
          )
          ..cubicTo(
            o.dx + 124,
            o.dy - 42,
            o.dx + 140,
            o.dy - 34,
            o.dx + 137,
            o.dy - 12,
          )
          ..cubicTo(
            o.dx + 132,
            o.dy + 12,
            o.dx + 116,
            o.dy + 32,
            o.dx + 92,
            o.dy + 30,
          )
          ..close();
        c
          ..drawPath(hood, _fill(_light(_black, 0.08)))
          ..drawPath(hood, _line(_light(_black, 0.32), 4));
      case BikeBar.flat || BikeBar.riser:
        final rise = switch ((g.bar, folding)) {
          (BikeBar.riser, _) => g.stabilisers ? 95.0 : 32.0,
          (_, true) => 0.0,
          _ => 12.0,
        };
        final grip = o + Offset(-12, -rise);
        _pipe(
          path([0, 0, 4, -rise * 0.4, 0, -rise * 0.8, -12, -rise]),
          27,
          _black,
        );
        // The grip points at the viewer: seen end on, with the lever below.
        c
          ..drawLine(
            grip + const Offset(14, 6),
            grip + const Offset(66, 44),
            _line(_alloy, 11),
          )
          ..drawLine(
            grip + const Offset(-34, 3),
            grip + const Offset(10, 0),
            _line(_black, 38),
          )
          ..drawLine(
            grip + const Offset(-32, -8),
            grip + const Offset(6, -11),
            _line(_light(_black, 0.35), 6),
          );
        if (g.battery || g.rack) _lamp();
      case BikeBar.aero:
        // Base bar with a low grip, and the extensions with arm pads.
        _pipe(path([-6, 6, 30, 8, 60, 20, 128, 12]), 26, _black);
        _pipe(path([-70, -42, 40, -44, 120, -46, 205, -72]), 22, _black);
        _tube(
          o + const Offset(-20, 0),
          o + const Offset(-20, -44),
          24,
          22,
          _black,
        );
        _tube(
          o + const Offset(-88, -62),
          o + const Offset(-10, -62),
          24,
          22,
          _light(_black, 0.12),
        );
        _pipe(path([122, 14, 136, 24, 142, 44, 134, 66]), 10, _alloy);
      case BikeBar.bullhorn:
        _pipe(
          path([0, 0, 40, 0, 70, 12, 104, 6, 134, 0, 146, -20, 156, -44]),
          29,
          _black,
        );
    }
    if (g.gears && !folding && g.bar != BikeBar.aero) _cable();
  }

  // The e-bike and the hybrid have a lamp.
  void _lamp() {
    final at = headTop + ahead * (g.tube * 0.6 + 16) + steer * 18;
    _tube(at - ahead * 14, at + ahead * 12, 30, 40, _black);
    c.drawCircle(at + ahead * 20, 14, _fill(const Color(0xFFF4F4F0)));
  }

  void _cable() {
    final into = headLow - steer * (g.tube * 0.7);
    final from = clamp + const Offset(30, 8);
    c.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(
          from.dx + 60,
          from.dy + 60,
          into.dx + 95,
          into.dy - 10,
          into.dx + g.tube * 0.5,
          into.dy,
        ),
      _line(_light(_black, 0.12), 6),
    );
  }

  // ---- drivetrain --------------------------------------------------------

  void _gear(Offset at, double r, Color k, {int teeth = 0}) {
    if (teeth > 0) {
      final p = _line(k, 5, cap: StrokeCap.butt);
      for (var i = 0; i < teeth; i++) {
        final a = i * 2 * math.pi / teeth;
        final u = Offset(math.cos(a), math.sin(a));
        c.drawLine(at + u * (r - 2), at + u * (r + 7), p);
      }
    }
    c.drawCircle(at, r - 5, _line(k, 10));
  }

  void _drivetrain() {
    final sprocket = g.gears ? 46.0 : 34.0;
    // Cassette: the big sprockets behind the small ones.
    if (g.gears) {
      final big = g.bar == BikeBar.riser ? 92.0 : 66.0;
      for (var r = big; r >= 28; r -= 9) {
        c
          ..drawCircle(rear, r, _fill(Color.lerp(_alloy, _steel, r / big)!))
          ..drawCircle(rear, r, _line(const Color(0xFF3A3D42), 3));
      }
    } else {
      _gear(rear, sprocket, _alloy, teeth: 16);
    }

    if (g.battery) {
      // Mid motor around the cranks.
      final m = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: bb + const Offset(8, 4),
          width: 175,
          height: 150,
        ),
        const Radius.circular(56),
      );
      c
        ..drawRRect(m, _fill(_black))
        ..drawRRect(m, _line(_light(_black, 0.22), 5));
    }

    // Chain: tight on top, over the derailleur's two wheels below.
    final r = g.chainring;
    final chain = _line(const Color(0xFF9BA1A8), 9, cap: StrokeCap.butt);
    final links = _line(const Color(0xFF45494E), 3, cap: StrokeCap.butt);
    final Path run;
    if (g.gears) {
      final upper = rear + const Offset(18, 82);
      final lower = rear + const Offset(-4, 160);
      final f = g.wheelR < 250 ? 0.62 : 1.0;
      final j1 = rear + (upper - rear) * f;
      final j2 = rear + (lower - rear) * f;
      run = Path()
        ..moveTo(bb.dx, bb.dy - r)
        ..lineTo(rear.dx, rear.dy - sprocket)
        ..moveTo(rear.dx + sprocket * 0.9, rear.dy + sprocket * 0.4)
        ..lineTo(j1.dx + 14, j1.dy)
        ..lineTo(j2.dx - 14, j2.dy)
        ..lineTo(j2.dx, j2.dy + 15)
        ..lineTo(bb.dx, bb.dy + r);
      c
        ..drawPath(run, chain)
        ..drawPath(run, links);
      _tube(rear + const Offset(2, 24), j1, 26, 24, _black);
      _tube(j1, j2, 22, 20, _black);
      for (final j in [j1, j2]) {
        c
          ..drawCircle(j, 17, _fill(_dark(_black, 0.3)))
          ..drawCircle(j, 15, _line(_alloy, 4))
          ..drawCircle(j, 5, _fill(_alloy));
      }
    } else {
      run = Path()
        ..moveTo(bb.dx, bb.dy - r)
        ..lineTo(rear.dx, rear.dy - sprocket)
        ..moveTo(rear.dx, rear.dy + sprocket)
        ..lineTo(bb.dx, bb.dy + r);
      c
        ..drawPath(run, chain)
        ..drawPath(run, links);
    }

    // Chainring, its spider, then the near crank and pedal.
    _gear(bb, r, _alloy, teeth: (r * 0.44).round());
    if (g.gears && r > 90) _gear(bb, r * 0.76, _steel);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + 0.35;
      c.drawLine(
        bb,
        bb + Offset(math.cos(a), math.sin(a)) * (r - 10),
        _line(_black, 15),
      );
    }
    _crankArm(1);
    c
      ..drawCircle(bb, 25, _fill(_black))
      ..drawCircle(bb, 25, _line(_steel, 4))
      ..drawCircle(bb, 9, _fill(_alloy));
  }

  /// [side] 1 is the near crank, pointing forward; -1 the far one, behind.
  void _crankArm(int side) {
    const a = 0.32;
    final u = Offset(math.cos(a), math.sin(a)) * side.toDouble();
    final end = bb + u * g.crank;
    final near = side > 0;
    final k = near ? _alloy : _dark(_steel, 0.45);
    _tube(bb, end, 32, 22, k);
    final body = Rect.fromCenter(center: end, width: 92, height: 22);
    c
      ..drawRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(8)),
        _fill(near ? _light(_black, 0.12) : _dark(_black, 0.25)),
      )
      ..drawCircle(end, 8, _fill(near ? _light(_alloy, 0.3) : _steel));
  }
}
