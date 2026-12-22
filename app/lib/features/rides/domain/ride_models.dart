import '../../../core/models/geo_point.dart';
import '../../../core/models/route_line.dart';

/// A finished ride as shown in history, summary and analytics.
class RideRecord {
  const RideRecord({
    required this.id,
    required this.title,
    required this.startedAt,
    required this.distanceM,
    required this.movingTime,
    required this.elapsedTime,
    required this.avgSpeedMps,
    required this.maxSpeedMps,
    required this.elevationGainM,
    required this.elevationLossM,
    required this.route,
    this.caloriesKcal,
    this.groupName,
    this.groupSize,
    this.elevationProfile = const [],
    this.attempt,
    this.name,
    this.bikeId,
    this.onThisPhone = false,
  });

  final String id;
  final String title;
  final DateTime startedAt;
  final double distanceM;
  final Duration movingTime;
  final Duration elapsedTime;
  final double avgSpeedMps;
  final double maxSpeedMps;
  final double elevationGainM;
  final double elevationLossM;
  final RouteLine route;
  final int? caloriesKcal;
  final String? groupName;
  final int? groupSize;
  final List<double> elevationProfile;

  /// Name of the record attempt this ride was.
  final String? attempt;

  /// The name the rider gave it; null while unnamed. [title] is what lists
  /// show: this name, else the attempt's, else [untitled].
  final String? name;

  static const untitled = 'Untitled ride';

  /// The bike it was ridden on (`bikes.id`), if the rider picked one.
  final String? bikeId;

  /// Longest name a rider can give a ride (the server checks it too).
  static const maxNameLength = 80;

  bool get isNamed => name != null;

  /// Every recorded point is here, so the ride can be exported.
  final bool onThisPhone;

  /// Shorter than this is a forgotten or indoor start, not a ride.
  static const minDistanceM = 50.0;
  bool get hasDistance => distanceM >= minDistanceM;

  /// Minutes per km.
  Duration get pace => distanceM == 0
      ? Duration.zero
      : Duration(seconds: (movingTime.inSeconds / (distanceM / 1000)).round());
}

/// A name as the rider typed it, or null when there's nothing to keep.
String? cleanRideName(String? raw) {
  final s = raw?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
  if (s.isEmpty) return null;
  return s.length > RideRecord.maxNameLength
      ? s.substring(0, RideRecord.maxNameLength).trimRight()
      : s;
}

/// Live ride state shown on the tracking screen.
class LiveRideSnapshot {
  const LiveRideSnapshot({
    required this.elapsed,
    required this.distanceM,
    required this.speedMps,
    required this.avgSpeedMps,
    required this.maxSpeedMps,
    required this.elevationGainM,
    required this.caloriesKcal,
    required this.route,
    required this.gpsAccuracyM,
    required this.online,
    required this.batteryPct,
    required this.pendingPoints,
    required this.lastSync,
    required this.groupRiders,
    this.paused = false,
    this.standing = false,
    this.charging = false,
    this.lastFix,
  });

  static const lowBatteryPct = 20;

  final Duration elapsed;
  final double distanceM;
  final double speedMps;
  final double avgSpeedMps;
  final double maxSpeedMps;
  final double elevationGainM;
  final int? caloriesKcal;
  final RouteLine route;
  final double? gpsAccuracyM;
  final bool online;
  final int? batteryPct;
  final int pendingPoints;
  final DateTime? lastSync;
  final int groupRiders;
  final bool paused;

  /// Recording, but the rider isn't moving.
  final bool standing;
  final bool charging;

  bool get batteryLow =>
      !charging && batteryPct != null && batteryPct! <= lowBatteryPct;

  /// Latest fix even if it wasn't good enough to record.
  final GeoPoint? lastFix;

  GeoPoint? get position => route.end ?? lastFix;
}

/// Average rides per week since the first ride. A rider's first seven days
/// count as one full week, so one ride today reads 1.0 and not 7.0.
double ridesPerWeek(List<RideRecord> rides, DateTime now) {
  if (rides.isEmpty) return 0;
  final first = rides
      .map((r) => r.startedAt)
      .reduce((a, b) => a.isBefore(b) ? a : b);
  final weeks = now.difference(first).inHours / (24 * 7);
  return rides.length / (weeks < 1 ? 1 : weeks);
}

/// Distance over moving time across all rides, so a long ride counts for more
/// than a short one.
double averageSpeedMps(List<RideRecord> rides) {
  final seconds = rides.fold<int>(0, (a, r) => a + r.movingTime.inSeconds);
  if (seconds == 0) return 0;
  return rides.fold<double>(0, (a, r) => a + r.distanceM) / seconds;
}

/// The rider's best rides. Null values: no ride counts yet.
class RideBests {
  const RideBests({this.longest, this.fastest, this.mostClimb});
  final RideRecord? longest;
  final RideRecord? fastest;
  final RideRecord? mostClimb;

  bool get isEmpty => longest == null;
}

/// Very short rides don't count: their average speed says little.
RideBests bestsOf(List<RideRecord> rides) {
  RideRecord? best(double Function(RideRecord r) by) {
    RideRecord? top;
    for (final r in rides) {
      if (r.distanceM < 1000 || by(r) <= 0) continue;
      if (top == null || by(r) > by(top)) top = r;
    }
    return top;
  }

  return RideBests(
    longest: best((r) => r.distanceM),
    fastest: best((r) => r.avgSpeedMps),
    mostClimb: best((r) => r.elevationGainM.roundToDouble()),
  );
}

/// Weekly aggregates for analytics.
class WeeklyStats {
  const WeeklyStats({
    required this.dayLabels,
    required this.dayKm,
    required this.totalKm,
    required this.rides,
    required this.movingTime,
    required this.elevationM,
  });
  final List<String> dayLabels;
  final List<double> dayKm;
  final double totalKm;
  final int rides;
  final Duration movingTime;
  final double elevationM;
}
