import 'dart:math' as math;

import '../models/geo_point.dart';

/// Realistic sample data for UI previews in **dev builds only** (see
/// `previewDataProvider`). Production builds show real data or empty states.
/// Locations: central Bengaluru, a common early-morning cycling loop.
abstract final class SampleData {
  static const cubbonPark = GeoPoint(12.9763, 77.5929);

  static const _loopWaypoints = [
    GeoPoint(12.9763, 77.5929),
    GeoPoint(12.9796, 77.5907),
    GeoPoint(12.9830, 77.5960),
    GeoPoint(12.9788, 77.5996),
    GeoPoint(12.9756, 77.6060),
    GeoPoint(12.9719, 77.6070),
    GeoPoint(12.9656, 77.6000),
    GeoPoint(12.9700, 77.5950),
    GeoPoint(12.9763, 77.5929),
  ];

  /// ~12 km loop densified to smooth points with a tiny deterministic wobble.
  static final List<GeoPoint> loopRoute = _densify(_loopWaypoints, 24);

  /// The first ~60 % of the loop: used as "ride in progress".
  static List<GeoPoint> get liveRoute =>
      loopRoute.sublist(0, (loopRoute.length * 0.6).round());

  static List<GeoPoint> _densify(List<GeoPoint> pts, int steps) {
    final out = <GeoPoint>[];
    final rnd = math.Random(7);
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i], b = pts[i + 1];
      for (var s = 0; s < steps; s++) {
        final t = s / steps;
        final wobble = (rnd.nextDouble() - 0.5) * 0.00008;
        out.add(
          GeoPoint(
            a.lat + (b.lat - a.lat) * t + wobble,
            a.lng + (b.lng - a.lng) * t + wobble,
          ),
        );
      }
    }
    out.add(pts.last);
    return out;
  }

  /// Elevation profile (metres) matching [loopRoute] length.
  static final List<double> loopElevation = [
    for (var i = 0; i < loopRoute.length; i++)
      905 + 14 * math.sin(i / 18) + 6 * math.sin(i / 5),
  ];
}
