import 'dart:math' as math;

import '../../../core/models/geo_point.dart';
import '../../../core/utils/geo.dart';
import 'journey.dart';

/// The line a rider follows during a ride (ADR-030). A copy of the journey's
/// route, kept with the ride, so it works without a connection.
class FollowedRoute {
  const FollowedRoute({
    required this.name,
    required this.destination,
    required this.points,
    required this.distanceM,
  });

  FollowedRoute.fromJourney(Journey j)
    : name = j.name,
      destination = j.to.shortLabel,
      points = j.route,
      distanceM = j.distanceM;

  factory FollowedRoute.fromJson(Map<String, dynamic> m) => FollowedRoute(
    name: m['name'] as String,
    destination: m['to'] as String,
    distanceM: (m['distance_m'] as num).toDouble(),
    points: [
      for (final c in m['line'] as List<dynamic>)
        GeoPoint(
          ((c as List<dynamic>)[0] as num).toDouble(),
          (c[1] as num).toDouble(),
        ),
    ],
  );

  final String name;
  final String destination;
  final List<GeoPoint> points;

  /// Length by road; the line itself cuts corners.
  final double distanceM;

  Map<String, Object?> toJson() => {
    'name': name,
    'to': destination,
    'distance_m': distanceM,
    'line': [
      for (final p in points) [p.lat, p.lng],
    ],
  };
}

enum FollowStatus {
  /// Not on the route yet: riding there from home, for example.
  approaching,
  onRoute,
  offRoute,
  arrived,
}

/// Where the rider is along the route.
class FollowState {
  const FollowState({
    required this.route,
    this.status = FollowStatus.approaching,
    this.awayM,
    this.remainingM = 0,
  });

  final FollowedRoute route;
  final FollowStatus status;

  /// Metres to the nearest part of the route; null before the first fix.
  final double? awayM;

  /// Metres by road to the destination, from where the rider was last on it.
  final double remainingM;
}

/// Finds the rider's place along a line, fix by fix.
///
/// Routes cross themselves, and there-and-back routes use the same road twice,
/// so the nearest point alone isn't enough: a place close to the last one wins.
class RouteFollower {
  RouteFollower(this.route) : _cum = _lengths(route.points);

  final FollowedRoute route;
  final List<double> _cum;

  double? _alongM;

  /// The furthest point reached on this stretch.
  double _peakM = 0;
  double? _awayM;
  DateTime? _offSince;
  FollowStatus _status = FollowStatus.approaching;

  /// Off the line for this long before it is called off route: a fuel stop or
  /// one bad fix isn't a wrong turn.
  static const offAfter = Duration(seconds: 15);

  /// How far around the last place is searched first.
  static const _behindM = 200.0, _aheadM = 3000.0;
  static const _arrivedM = 60.0;

  double get lineM => _cum.isEmpty ? 0 : _cum.last;

  /// How far from the line still counts as on it. A line drawn with few
  /// points runs further from the real road, so it gets more room.
  late final double toleranceM = route.points.length < 2
      ? 60
      : (lineM / (route.points.length - 1) * 0.15).clamp(60, 1500).toDouble();

  FollowState get state => FollowState(
    route: route,
    status: _status,
    awayM: _awayM,
    remainingM: lineM == 0
        ? 0
        : (lineM - (_alongM ?? 0)) / lineM * route.distanceM,
  );

  FollowState update(GeoPoint p, DateTime at, {double accuracyM = 0}) {
    if (route.points.length < 2 || _status == FollowStatus.arrived) {
      return state;
    }
    final limit = toleranceM + math.min(accuracyM, 50);
    final hit = _locate(p, limit);
    _awayM = hit.away;
    if (hit.away <= limit) {
      final near = _alongM != null && hit.along >= _peakM - _behindM;
      _peakM = near ? math.max(_peakM, hit.along) : hit.along;
      _alongM = hit.along;
      _offSince = null;
      _status = lineM - hit.along <= _arrivedM
          ? FollowStatus.arrived
          : FollowStatus.onRoute;
    } else if (_alongM != null) {
      _offSince ??= at;
      if (at.difference(_offSince!) >= offAfter) {
        _status = FollowStatus.offRoute;
      }
    }
    return state;
  }

  ({double away, double along}) _locate(GeoPoint p, double limit) {
    final last = _alongM;
    var nearest = (away: double.infinity, along: 0.0);
    // Close to the last place. Going back counts against it more than going on:
    // where an out-and-back route turns, the rider is on the way back.
    ({double away, double along})? local;
    var localScore = double.infinity;
    // Each stretch within the limit, by its nearest point.
    ({double away, double along})? run, jump;
    void closeRun() {
      final r = run;
      if (r == null) return;
      run = null;
      if (jump == null) {
        jump = r;
      } else if (last != null &&
          (r.along - last).abs() < (jump!.along - last).abs()) {
        jump = r;
      }
    }

    final kx = 111320 * math.cos(p.lat * math.pi / 180);
    const ky = 110540.0;
    final pts = route.points;
    for (var i = 1; i < pts.length; i++) {
      final ax = (pts[i - 1].lng - p.lng) * kx;
      final ay = (pts[i - 1].lat - p.lat) * ky;
      final dx = (pts[i].lng - p.lng) * kx - ax;
      final dy = (pts[i].lat - p.lat) * ky - ay;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
      final x = ax + t * dx, y = ay + t * dy;
      final c = (
        away: math.sqrt(x * x + y * y),
        along: _cum[i - 1] + t * (_cum[i] - _cum[i - 1]),
      );
      if (c.away < nearest.away) nearest = c;
      if (c.away > limit) {
        closeRun();
        continue;
      }
      if (run == null || c.away < run!.away) run = c;
      if (last != null &&
          c.along >= _peakM - _behindM &&
          c.along <= _peakM + _aheadM) {
        final on = c.along - _peakM;
        final score = c.away + (on < 0 ? -0.2 * on : 0.02 * on);
        if (score < localScore) {
          localScore = score;
          local = c;
        }
      }
    }
    closeRun();
    // Not on the route before: its first stretch here, so a loop starts at
    // its start and not at its end.
    return local ?? jump ?? nearest;
  }

  static List<double> _lengths(List<GeoPoint> pts) {
    if (pts.isEmpty) return const [];
    final out = <double>[0];
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      out.add(out.last + haversineM(a.lat, a.lng, b.lat, b.lng));
    }
    return out;
  }
}
