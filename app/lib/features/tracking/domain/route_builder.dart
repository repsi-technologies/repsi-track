import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/models/geo_point.dart';
import '../../../core/models/route_line.dart';
import '../../../core/utils/geo.dart';
import 'track_point.dart';

/// Turns recorded fixes into the line drawn on maps (docs/04 → Route line).
/// For drawing only: stored points and the ride's distance never change.
///
/// 1. Break the line where recording stopped or the signal was lost.
/// 2. Drop lone spikes and the scribble of standing still.
/// 3. Smooth with a Kalman filter and a backward (RTS) pass. Each fix counts
///    by its own accuracy, so good fixes keep corners sharp and poor ones
///    don't make the line wander.
/// 4. Remove points that change nothing visible (within [_simplifyM]).
///
/// `web/live/route.js` is the same code for the public page; the fixture
/// test/fixtures/route_line.json keeps the two in step.
RouteLine buildRouteLine(
  List<TrackPoint> track, {
  List<PauseSpan> pauses = const [],
  double simplifyM = _simplifyM,
}) {
  final parts = <List<GeoPoint>>[];
  var run = <TrackPoint>[];
  void close() {
    if (run.isNotEmpty) parts.add(_draw(run, simplifyM));
    run = [];
  }

  for (final p in track) {
    if (run.isNotEmpty) {
      final last = run.last;
      final d = haversineM(last.lat, last.lng, p.lat, p.lng);
      final s = p.timeUtc.difference(last.timeUtc).inMilliseconds / 1000;
      final paused = pauses.any((x) => x.splits(last.timeUtc, p.timeUtc));
      if ((paused && d > _pauseJumpM) || (s >= _lostS && d > _lostM)) close();
    }
    run.add(p);
  }
  close();
  return RouteLine(parts);
}

/// Moved further than this while paused → a jump, not a ridden line.
const _pauseJumpM = 30.0;

/// No fix for this long and this far → the signal was lost.
const _lostS = 20.0;
const _lostM = 150.0;

/// How hard a cyclist brakes, turns or speeds up (m/s²). Higher follows the
/// raw fixes more closely.
const _accel = 1.8;
const _simplifyM = 1.0;

List<GeoPoint> _draw(List<TrackPoint> run, double simplifyM) {
  final lat0 = run.first.lat, lng0 = run.first.lng;
  final perLat = earthRadiusM * math.pi / 180;
  final perLng = perLat * math.cos(lat0 * math.pi / 180);
  var pts = [
    for (final p in run)
      _Fix(
        (p.lng - lng0) * perLng,
        (p.lat - lat0) * perLat,
        p.timeUtc.millisecondsSinceEpoch / 1000,
        p.accuracyM,
      ),
  ];
  pts = _withoutStandingStill(_withoutSpikes(pts));
  final line = _simplify(_smooth(pts), simplifyM);
  return [
    for (final (x, y) in line) GeoPoint(lat0 + y / perLat, lng0 + x / perLng),
  ];
}

class _Fix {
  const _Fix(this.x, this.y, this.t, this.acc);
  final double x, y, t, acc;
  double to(_Fix o) => _dist(x, y, o.x, o.y);
}

double _dist(double ax, double ay, double bx, double by) =>
    math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));

/// A single fix far off to the side that the next one takes back.
List<_Fix> _withoutSpikes(List<_Fix> p) {
  if (p.length < 3) return p;
  final out = [p.first];
  for (var i = 1; i < p.length - 1; i++) {
    final a = out.last.to(p[i]), b = p[i].to(p[i + 1]);
    final far = math.max(25.0, 3 * p[i].acc);
    if (a > far && b > far && a + b > 4 * out.last.to(p[i + 1])) continue;
    out.add(p[i]);
  }
  return out..add(p.last);
}

/// While stopped, GPS wanders a few metres around the rider.
List<_Fix> _withoutStandingStill(List<_Fix> p) {
  if (p.length < 3) return p;
  final out = [p.first];
  for (var i = 1; i < p.length - 1; i++) {
    if (out.last.to(p[i]) >= math.max(2.5, 0.5 * p[i].acc)) out.add(p[i]);
  }
  return out..add(p.last);
}

/// Constant-velocity Kalman filter, then the Rauch–Tung–Striebel pass back.
List<(double, double)> _smooth(List<_Fix> p) {
  final n = p.length;
  if (n < 3) return [for (final f in p) (f.x, f.y)];
  // Per step: filtered state (position, speed) for x and y, its covariance,
  // and the predicted covariance. x and y share the covariance.
  final xs = Float64List(n), vx = Float64List(n);
  final ys = Float64List(n), vy = Float64List(n);
  final p00 = Float64List(n), p01 = Float64List(n), p11 = Float64List(n);
  final q00 = Float64List(n), q01 = Float64List(n), q11 = Float64List(n);

  double noise(_Fix f) {
    final s = 0.6 * f.acc.clamp(3.0, 30.0);
    return s * s;
  }

  xs[0] = p[0].x;
  ys[0] = p[0].y;
  p00[0] = noise(p[0]);
  p11[0] = 100;
  for (var k = 1; k < n; k++) {
    final dt = math.max(0.1, p[k].t - p[k - 1].t);
    final a2 = _accel * _accel;
    q00[k] =
        p00[k - 1] +
        2 * dt * p01[k - 1] +
        dt * dt * p11[k - 1] +
        a2 * dt * dt * dt * dt / 4;
    q01[k] = p01[k - 1] + dt * p11[k - 1] + a2 * dt * dt * dt / 2;
    q11[k] = p11[k - 1] + a2 * dt * dt;
    final s = q00[k] + noise(p[k]);
    final g0 = q00[k] / s, g1 = q01[k] / s;
    final ex = p[k].x - (xs[k - 1] + dt * vx[k - 1]);
    final ey = p[k].y - (ys[k - 1] + dt * vy[k - 1]);
    xs[k] = xs[k - 1] + dt * vx[k - 1] + g0 * ex;
    vx[k] = vx[k - 1] + g1 * ex;
    ys[k] = ys[k - 1] + dt * vy[k - 1] + g0 * ey;
    vy[k] = vy[k - 1] + g1 * ey;
    p00[k] = (1 - g0) * q00[k];
    p01[k] = (1 - g0) * q01[k];
    p11[k] = q11[k] - g1 * q01[k];
  }
  for (var k = n - 2; k >= 0; k--) {
    final dt = math.max(0.1, p[k + 1].t - p[k].t);
    final det = q00[k + 1] * q11[k + 1] - q01[k + 1] * q01[k + 1];
    final a = p00[k] + dt * p01[k], b = p01[k];
    final c = p01[k] + dt * p11[k], d = p11[k];
    final c00 = (a * q11[k + 1] - b * q01[k + 1]) / det;
    final c01 = (b * q00[k + 1] - a * q01[k + 1]) / det;
    final c10 = (c * q11[k + 1] - d * q01[k + 1]) / det;
    final c11 = (d * q00[k + 1] - c * q01[k + 1]) / det;
    final dx = xs[k + 1] - (xs[k] + dt * vx[k]), dvx = vx[k + 1] - vx[k];
    final dy = ys[k + 1] - (ys[k] + dt * vy[k]), dvy = vy[k + 1] - vy[k];
    xs[k] += c00 * dx + c01 * dvx;
    vx[k] += c10 * dx + c11 * dvx;
    ys[k] += c00 * dy + c01 * dvy;
    vy[k] += c10 * dy + c11 * dvy;
  }
  return [for (var k = 0; k < n; k++) (xs[k], ys[k])];
}

/// Douglas–Peucker without recursion (a day's ride has thousands of points).
List<(double, double)> _simplify(List<(double, double)> p, double withinM) {
  if (p.length < 3) return p;
  final keep = List<bool>.filled(p.length, false);
  keep[0] = keep[p.length - 1] = true;
  final todo = [(0, p.length - 1)];
  while (todo.isNotEmpty) {
    final (from, to) = todo.removeLast();
    var worst = withinM, at = -1;
    for (var i = from + 1; i < to; i++) {
      final d = _toSegment(p[i], p[from], p[to]);
      if (d > worst) (worst, at) = (d, i);
    }
    if (at < 0) continue;
    keep[at] = true;
    todo
      ..add((from, at))
      ..add((at, to));
  }
  return [
    for (var i = 0; i < p.length; i++)
      if (keep[i]) p[i],
  ];
}

double _toSegment((double, double) p, (double, double) a, (double, double) b) {
  final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
  final len2 = dx * dx + dy * dy;
  final t = len2 == 0
      ? 0.0
      : (((p.$1 - a.$1) * dx + (p.$2 - a.$2) * dy) / len2).clamp(0.0, 1.0);
  return _dist(p.$1, p.$2, a.$1 + t * dx, a.$2 + t * dy);
}

/// The line of a ride of any length, worked out piece by piece.
///
/// Smoothing the whole track again for every fix is fine for a day's ride but
/// not for one of 300,000 points. Full pieces are drawn once and kept, a little
/// coarser than the newest, which stays exactly as [buildRouteLine] draws it.
class GrowingRouteLine {
  GrowingRouteLine({this.pieceLength = 2000});

  /// Points per finished piece. Shorter rides are one piece.
  final int pieceLength;

  String? _rideId;
  int _done = 0; // index of the point the newest piece starts with
  final _parts = <List<GeoPoint>>[];

  RouteLine build(
    String? rideId,
    List<TrackPoint> track,
    List<PauseSpan> pauses,
  ) {
    if (rideId != _rideId || track.length <= _done) {
      _rideId = rideId;
      _done = 0;
      _parts.clear();
    }
    // The newest piece has 1 to 2 lengths, so the part just ridden is never
    // the coarse one.
    while (track.length - _done > 2 * pieceLength) {
      final end = _done + pieceLength;
      _join(
        _parts,
        buildRouteLine(
          track.sublist(_done, end + 1),
          pauses: pauses,
          simplifyM: _coarseM,
        ).parts,
        joined: _done > 0,
      );
      _done = end;
    }
    final tail = buildRouteLine(
      _done == 0 ? track : track.sublist(_done),
      pauses: pauses,
    );
    if (_parts.isEmpty) return tail;
    final all = [..._parts];
    _join(all, tail.parts, joined: true);
    return RouteLine(all);
  }

  static const _coarseM = 5.0;

  /// Pieces share their border point: the stretch goes on across it.
  static void _join(
    List<List<GeoPoint>> to,
    List<List<GeoPoint>> more, {
    required bool joined,
  }) {
    if (joined && to.isNotEmpty && more.isNotEmpty) {
      to.last = [...to.last, ...more.first.skip(1)];
      to.addAll(more.skip(1));
    } else {
      to.addAll(more);
    }
  }
}
