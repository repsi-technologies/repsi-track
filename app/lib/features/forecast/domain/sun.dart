import 'dart:math' as math;

import '../../../core/models/geo_point.dart';

/// The next sunset at [at] after [now] (UTC), by the sunrise equation: right
/// to a few minutes, and needs no internet. Null near the poles when the sun
/// doesn't set in the next day.
DateTime? nextSunset(GeoPoint at, DateTime now) {
  const rad = math.pi / 180;
  const j2000 = 2451545.0;
  final julian = now.toUtc().millisecondsSinceEpoch / 86400000 + 2440587.5;
  final today = (julian - j2000).floor();
  for (var n = today - 1; n <= today + 2; n++) {
    final noon = n - at.lng / 360;
    final m = (357.5291 + 0.98560028 * noon) % 360 * rad;
    final centre =
        1.9148 * math.sin(m) +
        0.02 * math.sin(2 * m) +
        0.0003 * math.sin(3 * m);
    final l = (m / rad + centre + 180 + 102.9372) % 360 * rad;
    final transit =
        j2000 + noon + 0.0053 * math.sin(m) - 0.0069 * math.sin(2 * l);
    final sinD = math.sin(l) * math.sin(23.4397 * rad);
    final cosD = math.cos(math.asin(sinD));
    final cosW =
        (math.sin(-0.833 * rad) - math.sin(at.lat * rad) * sinD) /
        (math.cos(at.lat * rad) * cosD);
    if (cosW.isNaN || cosW.abs() > 1) continue;
    final set = transit + math.acos(cosW) / rad / 360;
    final t = DateTime.fromMillisecondsSinceEpoch(
      ((set - 2440587.5) * 86400000).round(),
      isUtc: true,
    );
    if (t.isAfter(now)) {
      return t.difference(now) <= const Duration(hours: 25) ? t : null;
    }
  }
  return null;
}
