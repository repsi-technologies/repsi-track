import '../../../core/models/geo_point.dart';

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
  final List<GeoPoint> route;
  final int? caloriesKcal;
  final String? groupName;
  final int? groupSize;
  final List<double> elevationProfile;

  /// Minutes per km.
  Duration get pace => distanceM == 0
      ? Duration.zero
      : Duration(seconds: (movingTime.inSeconds / (distanceM / 1000)).round());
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
    this.lastFix,
  });

  final Duration elapsed;
  final double distanceM;
  final double speedMps;
  final double avgSpeedMps;
  final double maxSpeedMps;
  final double elevationGainM;
  final int? caloriesKcal;
  final List<GeoPoint> route;
  final double? gpsAccuracyM;
  final bool online;
  final int? batteryPct;
  final int pendingPoints;
  final DateTime? lastSync;
  final int groupRiders;
  final bool paused;

  /// Latest fix even if it wasn't good enough to record.
  final GeoPoint? lastFix;

  GeoPoint? get position => route.isEmpty ? lastFix : route.last;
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
