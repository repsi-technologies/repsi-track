/// Final numbers for a ride. JSON keys match the `public.rides` columns so
/// the sync worker (Stage 5) can upload the summary as-is.
class RideSummary {
  const RideSummary({
    required this.distanceM,
    required this.movingTime,
    required this.elapsedTime,
    required this.avgSpeedMps,
    required this.maxSpeedMps,
    required this.elevationGainM,
    required this.elevationLossM,
    required this.pointCount,
    this.caloriesKcal,
  });

  final double distanceM;
  final Duration movingTime;
  final Duration elapsedTime;
  final double avgSpeedMps;
  final double maxSpeedMps;
  final double elevationGainM;
  final double elevationLossM;
  final int pointCount;
  final int? caloriesKcal;

  Map<String, Object?> toJson() => {
    'distance_m': distanceM,
    'moving_time_s': movingTime.inSeconds,
    'elapsed_time_s': elapsedTime.inSeconds,
    'avg_speed_mps': avgSpeedMps,
    'max_speed_mps': maxSpeedMps,
    'elevation_gain_m': elevationGainM,
    'elevation_loss_m': elevationLossM,
    'calories_kcal': caloriesKcal,
    'point_count': pointCount,
  };

  factory RideSummary.fromJson(Map<String, dynamic> j) => RideSummary(
    distanceM: (j['distance_m'] as num?)?.toDouble() ?? 0,
    movingTime: Duration(seconds: (j['moving_time_s'] as num?)?.toInt() ?? 0),
    elapsedTime: Duration(seconds: (j['elapsed_time_s'] as num?)?.toInt() ?? 0),
    avgSpeedMps: (j['avg_speed_mps'] as num?)?.toDouble() ?? 0,
    maxSpeedMps: (j['max_speed_mps'] as num?)?.toDouble() ?? 0,
    elevationGainM: (j['elevation_gain_m'] as num?)?.toDouble() ?? 0,
    elevationLossM: (j['elevation_loss_m'] as num?)?.toDouble() ?? 0,
    caloriesKcal: (j['calories_kcal'] as num?)?.toInt(),
    pointCount: (j['point_count'] as num?)?.toInt() ?? 0,
  );
}
