import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/route_line.dart';
import '../theme/app_theme.dart';

/// Lightweight route thumbnail (no tiles) for lists: the route's shape, north
/// up, fitted into the box. Nothing is drawn across a jump.
class RouteSketch extends StatelessWidget {
  const RouteSketch({
    super.key,
    required this.route,
    this.size = const Size(72, 72),
  });
  final RouteLine route;
  final Size size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: size, painter: _RoutePainter(route));
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.route);
  final RouteLine route;

  @override
  void paint(Canvas canvas, Size size) {
    final first = route.start;
    if (first == null || route.points.length < 2) return;
    // A degree of longitude is shorter than one of latitude.
    final squash = math.cos(first.lat * math.pi / 180);
    var minLat = first.lat,
        maxLat = minLat,
        minLng = first.lng * squash,
        maxLng = minLng;
    for (final p in route.points) {
      final lng = p.lng * squash;
      if (p.lat < minLat) minLat = p.lat;
      if (p.lat > maxLat) maxLat = p.lat;
      if (lng < minLng) minLng = lng;
      if (lng > maxLng) maxLng = lng;
    }
    const pad = 4.0;
    final w = size.width - pad * 2, h = size.height - pad * 2;
    final spanLat = (maxLat - minLat).abs() < 1e-9 ? 1e-9 : maxLat - minLat;
    final spanLng = (maxLng - minLng).abs() < 1e-9 ? 1e-9 : maxLng - minLng;
    final scale = (w / spanLng) < (h / spanLat) ? w / spanLng : h / spanLat;
    final dx = pad + (w - spanLng * scale) / 2,
        dy = pad + (h - spanLat * scale) / 2;

    final path = Path();
    for (final part in route.parts) {
      for (final (i, p) in part.indexed) {
        final o = Offset(
          dx + (p.lng * squash - minLng) * scale,
          dy + (maxLat - p.lat) * scale,
        );
        i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.flame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RoutePainter old) => old.route != route;
}

/// Elevation profile area chart.
class ElevationChart extends StatelessWidget {
  const ElevationChart({super.key, required this.values, this.height = 96});
  final List<double> values;
  final double height;

  /// Smallest height the chart spans, so GPS wobble on a flat road isn't
  /// drawn as a climb.
  static const double minSpanM = 20;

  /// Lowest and highest metres on the chart.
  static (double, double) scale(List<double> values) {
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    if (high - low >= minSpanM) return (low, high);
    final middle = (low + high) / 2;
    return (middle - minSpanM / 2, middle + minSpanM / 2);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _ElevationPainter(values)),
  );
}

class _ElevationPainter extends CustomPainter {
  _ElevationPainter(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final (minV, maxV) = ElevationChart.scale(values);
    final span = maxV - minV;
    Offset at(int i) => Offset(
      size.width * i / (values.length - 1),
      size.height - (values[i] - minV) / span * (size.height - 8) - 4,
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = AppColors.surfaceHigh);
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _ElevationPainter old) => old.values != values;
}
