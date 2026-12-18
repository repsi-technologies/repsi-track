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

  /// Both points this inaccurate and the step smaller than the error → jitter.
  static const jitterAccuracyM = 15.0;

  static const _elevationWindow = Duration(seconds: 30);
  static const _elevationStepM = 3.0;

  TrackPoint? _last;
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
    final prev = _last;
    _last = p;
    _points++;
    double? segmentSpeed;
    if (prev != null && !newSegment) {
      final d = haversineM(prev.lat, prev.lng, p.lat, p.lng);
      final dt = p.timeUtc.difference(prev.timeUtc).inMilliseconds / 1000;
      final jitter =
          prev.accuracyM > jitterAccuracyM &&
          p.accuracyM > jitterAccuracyM &&
          d < math.max(prev.accuracyM, p.accuracyM);
      if (!jitter && dt > 0) {
        _distanceM += d;
        segmentSpeed = d / dt;
        if (segmentSpeed > movingSpeedMps) _movingS += dt;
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

  /// GPS altitude averaged over 30 s, counted only in 3 m steps.
  void _addAltitude(DateTime t, double alt) {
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
