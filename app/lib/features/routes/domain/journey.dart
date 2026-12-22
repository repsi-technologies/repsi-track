import 'dart:math' as math;

import '../../../core/models/geo_point.dart';
import '../../../core/utils/geo.dart';

/// A place found by name ("Coimbatore").
class GeoPlace {
  const GeoPlace({required this.label, required this.point});
  final String label;
  final GeoPoint point;

  /// "Coimbatore, Tamil Nadu, India" → "Coimbatore".
  String get shortLabel => label.split(',').first.trim();
}

/// One way between two places, from the cycling router.
class PlannedRoute {
  const PlannedRoute({
    required this.points,
    required this.distanceM,
    required this.durationS,
    this.popularity = 0,
  });
  final List<GeoPoint> points;
  final double distanceM;
  final double durationS;

  /// Share of the route on roads other riders use most (0–1), ADR-027.
  final double popularity;

  PlannedRoute withPopularity(double p) => PlannedRoute(
    points: points,
    distanceM: distanceM,
    durationS: durationS,
    popularity: p,
  );
}

/// A cell of the popular-routes layer: at least [PopularCell.minRiders]
/// different riders went through it.
class PopularCell {
  const PopularCell({required this.center, required this.riders});
  final GeoPoint center;
  final int riders;

  /// The server never returns fewer: a cell can't point at one person.
  static const minRiders = 3;
}

/// Share of [route]'s length that runs through [cells] (each a square of
/// [cellDeg] degrees around its centre).
double popularityOf(
  List<GeoPoint> route,
  List<PopularCell> cells,
  double cellDeg,
) {
  if (route.length < 2 || cells.isEmpty || cellDeg <= 0) return 0;
  final hot = {
    for (final c in cells)
      ((c.center.lat / cellDeg).floor(), (c.center.lng / cellDeg).floor()),
  };
  var total = 0.0, inHot = 0.0;
  for (var i = 1; i < route.length; i++) {
    final a = route[i - 1], b = route[i];
    final d = haversineM(a.lat, a.lng, b.lat, b.lng);
    // Long straight pieces are checked along the way, not just at the ends.
    final steps = math.max(1, (d / 200).ceil());
    for (var s = 0; s < steps; s++) {
      final f = (s + 0.5) / steps;
      final lat = a.lat + (b.lat - a.lat) * f;
      final lng = a.lng + (b.lng - a.lng) * f;
      final key = ((lat / cellDeg).floor(), (lng / cellDeg).floor());
      if (hot.contains(key)) inHot += d / steps;
    }
    total += d;
  }
  return total == 0 ? 0 : inHot / total;
}

/// The route most riders take; on a tie the shorter one.
PlannedRoute? mostRidden(List<PlannedRoute> routes) {
  if (routes.isEmpty) return null;
  return routes.reduce((a, b) {
    if ((a.popularity - b.popularity).abs() > 0.05) {
      return a.popularity > b.popularity ? a : b;
    }
    return a.distanceM <= b.distanceM ? a : b;
  });
}

/// Metres from [p] to the nearest point of [line] (a flat-earth
/// approximation, fine at the few-kilometre scale it is used for).
double distanceToLineM(GeoPoint p, List<GeoPoint> line) {
  if (line.isEmpty) return double.infinity;
  if (line.length == 1) {
    return haversineM(p.lat, p.lng, line.first.lat, line.first.lng);
  }
  final kx = 111320 * math.cos(p.lat * math.pi / 180);
  const ky = 110540.0;
  var best = double.infinity;
  for (var i = 1; i < line.length; i++) {
    final ax = (line[i - 1].lng - p.lng) * kx;
    final ay = (line[i - 1].lat - p.lat) * ky;
    final bx = (line[i].lng - p.lng) * kx;
    final by = (line[i].lat - p.lat) * ky;
    final dx = bx - ax, dy = by - ay;
    final len2 = dx * dx + dy * dy;
    var t = len2 == 0 ? 0.0 : -(ax * dx + ay * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final x = ax + t * dx, y = ay + t * dy;
    final d = math.sqrt(x * x + y * y);
    if (d < best) best = d;
  }
  return best;
}

/// A trip the rider sets out to do, such as Coimbatore to Chennai, over
/// one or many rides (ADR-027).
class Journey {
  const Journey({
    required this.id,
    required this.name,
    required this.from,
    required this.to,
    required this.route,
    required this.distanceM,
    required this.startsOn,
    required this.finishBy,
    this.groupId,
    this.groupName,
    this.ownerId,
  });

  final String id;
  final String name;
  final GeoPlace from;
  final GeoPlace to;
  final List<GeoPoint> route;
  final double distanceM;

  /// Local calendar days.
  final DateTime startsOn;
  final DateTime finishBy;
  final String? groupId;
  final String? groupName;
  final String? ownerId;

  /// A ride counts for the journey when it went this close to the route.
  static const corridorM = 3000.0;
}

/// A ride as the journey sees it: when, how far, and where it went.
typedef JourneyRide = ({
  DateTime startedAt,
  double distanceM,
  List<GeoPoint> track,
});

/// Distance ridden for [j]: rides from its first day on that went along
/// its route. Capped at the route's length.
double riddenFor(Journey j, Iterable<JourneyRide> rides) {
  final from = DateTime(j.startsOn.year, j.startsOn.month, j.startsOn.day);
  var m = 0.0;
  for (final r in rides) {
    if (r.startedAt.toLocal().isBefore(from)) continue;
    if (_alongRoute(r.track, j.route)) m += r.distanceM;
  }
  return math.min(m, j.distanceM);
}

bool _alongRoute(List<GeoPoint> track, List<GeoPoint> route) {
  if (track.isEmpty || route.isEmpty) return false;
  // A few points are enough to tell; long rides have tens of thousands.
  final step = math.max(1, track.length ~/ 40);
  var near = 0, seen = 0;
  for (var i = 0; i < track.length; i += step) {
    seen++;
    if (distanceToLineM(track[i], route) <= Journey.corridorM) near++;
  }
  return near * 2 >= seen;
}

/// Where a journey stands on [today] (local).
class JourneyProgress {
  JourneyProgress({
    required this.journey,
    required this.riddenM,
    required DateTime today,
  }) : _today = DateTime(today.year, today.month, today.day);

  final Journey journey;
  final double riddenM;
  final DateTime _today;

  double get remainingM => math.max(0, journey.distanceM - riddenM);
  double get fraction =>
      journey.distanceM == 0 ? 0 : (riddenM / journey.distanceM).clamp(0, 1);
  bool get done => remainingM < 100;

  DateTime get _end => DateTime(
    journey.finishBy.year,
    journey.finishBy.month,
    journey.finishBy.day,
  );
  DateTime get _start => DateTime(
    journey.startsOn.year,
    journey.startsOn.month,
    journey.startsOn.day,
  );

  /// Days left including today; 0 once the finish date has passed.
  int get daysLeft {
    final d = _end.difference(_today).inDays + 1;
    return d < 0 ? 0 : d;
  }

  int get totalDays => math.max(1, _end.difference(_start).inDays + 1);

  /// Kilometres a day from today to finish on time; null when the date has
  /// passed.
  double? get dailyNeededM => done
      ? 0
      : daysLeft == 0
      ? null
      : remainingM / daysLeft;

  /// Where an even pace would be by the end of today.
  double get plannedByTodayM {
    final elapsed = _today.difference(_start).inDays + 1;
    return journey.distanceM * (elapsed.clamp(0, totalDays) / totalDays);
  }

  /// Ahead (+) or behind (−) an even pace, in metres.
  double get aheadM => riddenM - plannedByTodayM;

  /// The highest milestone reached: 0, 10, 25, 50, 75, 90 or 100.
  int get milestone {
    final pct = fraction * 100;
    for (final m in const [100, 90, 75, 50, 25, 10]) {
      if (pct >= m - 0.001) return m;
    }
    return 0;
  }

  /// A line to keep the rider going, from the numbers.
  String get message {
    final to = journey.to.shortLabel;
    final km = (remainingM / 1000).round();
    if (done) return 'You made it to $to. Every kilometre of it.';
    if (_today.isBefore(_start)) {
      return 'Starts ${_daysWord(_start.difference(_today).inDays)}. '
          '${(journey.distanceM / 1000).round()} km to $to.';
    }
    if (daysLeft == 0) {
      return '$km km to go. The date has passed, the road hasn\'t: '
          'pick a new finish date and keep going.';
    }
    return switch (milestone) {
      90 => 'Final stretch: $km km to $to.',
      75 => 'Three quarters done. $to is getting close.',
      50 => 'Halfway to $to. The second half is yours.',
      25 => 'A quarter of the way. Keep the rhythm.',
      10 => 'The first 10 % are in the legs.',
      _ when riddenM == 0 => 'First pedal stroke today? $km km to $to.',
      _ =>
        aheadM >= 0
            ? 'On pace for $to. $km km left.'
            : '$km km to $to. A longer ride soon catches you up.',
    };
  }

  static String _daysWord(int d) => d <= 1 ? 'tomorrow' : 'in $d days';
}
