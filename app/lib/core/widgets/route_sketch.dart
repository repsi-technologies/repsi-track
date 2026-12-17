import 'package:flutter/material.dart';

import '../models/geo_point.dart';
import '../theme/app_theme.dart';

/// Lightweight route thumbnail (no tiles) for lists. Draws the polyline
/// normalised into the box, flame stroke with a soft glow.
class RouteSketch extends StatelessWidget {
  const RouteSketch({
    super.key,
    required this.route,
    this.size = const Size(72, 72),
  });
  final List<GeoPoint> route;
  final Size size;

  @override
  Widget build(BuildContext context) => Container(
    width: size.width,
    height: size.height,
    decoration: BoxDecoration(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
      border: Border.all(color: AppColors.border),
    ),
    child: CustomPaint(painter: _RoutePainter(route)),
  );
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.route);
  final List<GeoPoint> route;

  @override
  void paint(Canvas canvas, Size size) {
    if (route.length < 2) return;
    var minLat = route.first.lat,
        maxLat = minLat,
        minLng = route.first.lng,
        maxLng = minLng;
    for (final p in route) {
      if (p.lat < minLat) minLat = p.lat;
      if (p.lat > maxLat) maxLat = p.lat;
      if (p.lng < minLng) minLng = p.lng;
      if (p.lng > maxLng) maxLng = p.lng;
    }
    const pad = 10.0;
    final w = size.width - pad * 2, h = size.height - pad * 2;
    final spanLat = (maxLat - minLat).abs() < 1e-9 ? 1e-9 : maxLat - minLat;
    final spanLng = (maxLng - minLng).abs() < 1e-9 ? 1e-9 : maxLng - minLng;
    final scale = (w / spanLng) < (h / spanLat) ? w / spanLng : h / spanLat;
    final dx = pad + (w - spanLng * scale) / 2,
        dy = pad + (h - spanLat * scale) / 2;

    final path = Path();
    for (var i = 0; i < route.length; i++) {
      final o = Offset(
        dx + (route[i].lng - minLng) * scale,
        dy + (maxLat - route[i].lat) * scale,
      );
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.flame.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.flame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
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
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final span = (maxV - minV) == 0 ? 1 : maxV - minV;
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
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.flame.withValues(alpha: 0.35),
            AppColors.flame.withValues(alpha: 0),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.flameBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _ElevationPainter old) => old.values != values;
}
