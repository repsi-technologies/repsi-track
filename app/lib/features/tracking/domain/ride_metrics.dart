import 'dart:collection';
import 'dart:math' as math;

import '../../../core/utils/geo.dart';
import 'track_point.dart';

/// Running totals for a ride, updated one accepted point at a time
/// (docs/04 → Metrics). The same code rebuilds a ride from storage after the
/// app was killed, so live and recovered numbers always agree.
class RideMetrics {
  /// Segments slower than this don't count as moving time.
  static const movingSpeedMps = 0.8;

  /// Both points this inaccurate and the step smaller than the error → jitter:
  /// not counted yet, but measured again from the same point next time.
  static const jitterAccuracyM = 15.0;

  /// Seconds without a fix that make a gap rather than a slow stretch.
  static const _gapS = 30;

  /// A step this small, this long after the last point, is a sign of life from
  /// a record attempt standing still (PointFilter.standingEvery), not riding.
  static const _standingStepM = 5.0;
  static const _standingS = 55;

  static const _elevationWindow = Duration(seconds: 30);
  static const _elevationStepM = 3.0;

  TrackPoint? _last;

  /// Where the counted distance ends. Stays behind [_last] while the steps are
  /// smaller than the GPS error, so slow progress under trees still adds up.
  TrackPoint? _counted;
  double _distanceM = 0;
  double _movingS = 0;
  double _maxSpeedMps = 0;
  final _speeds = <double>[];
  final _alts = Queue<(DateTime, double)>();
  double? _refAlt;
  double _gainM = 0;
  double _lossM = 0;
  int _points = 0;

  double get distanceM => _distanceM;
  Duration get movingTime => Duration(milliseconds: (_movingS * 1000).round());
  double get maxSpeedMps => _maxSpeedMps;
  double get avgSpeedMps => _movingS == 0 ? 0 : _distanceM / _movingS;
  double get elevationGainM => _gainM;
  double get elevationLossM => _lossM;
  int get pointCount => _points;
  TrackPoint? get last => _last;

  /// Adds the next accepted point. [newSegment] marks the first point after a
  /// pause: the gap before it is not ridden distance.
  void add(TrackPoint p, {bool newSegment = false}) {
    final prev = _counted;
    _last = p;
    _points++;
    double? segmentSpeed;
    if (prev == null || newSegment) {
      _counted = p;
    } else {
      final d = haversineM(prev.lat, prev.lng, p.lat, p.lng);
      final dt = p.timeUtc.difference(prev.timeUtc).inMilliseconds / 1000;
      final jitter =
          prev.accuracyM > jitterAccuracyM &&
          p.accuracyM > jitterAccuracyM &&
          d < math.max(prev.accuracyM, p.accuracyM);
      final standing =
          dt >= _standingS &&
          d <
              movementStepM(
                accuracyM: p.accuracyM,
                speedMps: p.speedMps,
                leastM: _standingStepM,
              );
      if (!jitter) _counted = p;
      if (!jitter && !standing && dt > 0) {
        _distanceM += d;
        segmentSpeed = d / dt;
        if (segmentSpeed > movingSpeedMps) {
          _movingS += dt;
        } else if (dt > _gapS && _distanceM > d && _movingS > 0) {
          // No fixes for a while (signal lost, phone restarted), mostly spent
          // standing. The distance counts, so its riding time must too, or the
          // average ends up above the top speed.
          _movingS += math.min(dt, d / ((_distanceM - d) / _movingS));
        }
      }
    }
    if (newSegment) _speeds.clear();
    final v = (p.speedMps != null && p.speedMps! >= 0)
        ? p.speedMps!
        : segmentSpeed;
    if (v != null) {
      _speeds.add(v);
      if (_speeds.length > 3) _speeds.removeAt(0);
      // 3-point rolling median: one spiky fix can't set the max speed.
      if (_speeds.length == 3) {
        final m = ([..._speeds]..sort())[1];
        if (m > _maxSpeedMps) _maxSpeedMps = m;
      }
    }
    if (p.altitudeM != null) _addAltitude(p.timeUtc, p.altitudeM!);
  }

  /// GPS altitude averaged over 30 s, counted only in 3 m steps. A jump is
  /// the GPS correcting itself: counting starts again from the new height.
  void _addAltitude(DateTime t, double alt) {
    if (_alts.isNotEmpty && isAltitudeJump(_alts.last, (t, alt))) {
      _alts.clear();
      _refAlt = null;
    }
    _alts.addLast((t, alt));
    while (_alts.isNotEmpty &&
        t.difference(_alts.first.$1) > _elevationWindow) {
      _alts.removeFirst();
    }
    final smoothed = _alts.fold<double>(0, (a, e) => a + e.$2) / _alts.length;
    final ref = _refAlt;
    if (ref == null) {
      _refAlt = smoothed;
    } else if (smoothed - ref >= _elevationStepM) {
      _gainM += smoothed - ref;
      _refAlt = smoothed;
    } else if (ref - smoothed >= _elevationStepM) {
      _lossM += ref - smoothed;
      _refAlt = smoothed;
    }
  }
}

/// Whether the height changed faster than a bike can climb or drop. Phones often
/// report 0 m until enough satellites agree, then the real height at once.
bool isAltitudeJump((DateTime, double) from, (DateTime, double) to) {
  final seconds = to.$1.difference(from.$1).inMilliseconds / 1000;
  // 5 m/s is a 20% descent at 90 km/h; 25 m is ordinary GPS height noise.
  return (to.$2 - from.$2).abs() > 25 + 5 * math.max(0, seconds);
}

/// The heights of a ride for a chart, without jumps: what came before a jump
/// moves to meet the corrected height, so hills keep their shape.
List<double> levelAltitudes(List<(DateTime, double)> heights) {
  final out = List<double>.filled(heights.length, 0);
  var shift = 0.0;
  for (var i = heights.length - 1; i >= 0; i--) {
    if (i + 1 < heights.length && isAltitudeJump(heights[i], heights[i + 1])) {
      shift += heights[i + 1].$2 - heights[i].$2;
    }
    out[i] = heights[i].$2 + shift;
  }
  return out;
}

/// MET-based estimate; null without a rider weight (docs/04 → Calories).
int? estimateCalories({
  required double? weightKg,
  required double distanceM,
  required Duration movingTime,
}) {
  if (weightKg == null || weightKg <= 0 || movingTime.inSeconds == 0) {
    return null;
  }
  final kmh = distanceM / movingTime.inSeconds * 3.6;
  final met = kmh < 16
      ? 4
      : kmh < 19
      ? 6
      : kmh < 22
      ? 8
      : kmh < 25
      ? 10
      : 12;
  return (met * weightKg * movingTime.inSeconds / 3600).round();
}
