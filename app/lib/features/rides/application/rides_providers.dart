import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/preview/sample_data.dart';
import '../domain/ride_models.dart';

// Ride history comes from Drift + Supabase once the ride engine lands
// (Stages 4–5). Until then, dev builds show sample rides; prod shows the
// empty state.

final rideHistoryProvider = FutureProvider<List<RideRecord>>((ref) async {
  if (!ref.watch(previewDataProvider)) return const [];
  return _sampleRides();
});

final rideByIdProvider = FutureProvider.family<RideRecord?, String>((
  ref,
  id,
) async {
  final rides = await ref.watch(rideHistoryProvider.future);
  for (final r in rides) {
    if (r.id == id) return r;
  }
  return null;
});

final weeklyStatsProvider = Provider<WeeklyStats?>((ref) {
  if (!ref.watch(previewDataProvider)) return null;
  const km = [12.4, 0.0, 21.8, 8.6, 0.0, 34.2, 18.9];
  return WeeklyStats(
    dayLabels: const ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    dayKm: km,
    totalKm: km.fold(0, (a, b) => a + b),
    rides: km.where((k) => k > 0).length,
    movingTime: const Duration(hours: 4, minutes: 52),
    elevationM: 642,
  );
});

final monthlyKmProvider = Provider<List<double>>((ref) {
  if (!ref.watch(previewDataProvider)) return const [];
  return const [62, 88, 74, 112, 96, 131];
});

/// Preview of an in-progress ride for the live tracking screen.
final previewLiveRideProvider = Provider<LiveRideSnapshot?>((ref) {
  if (!ref.watch(previewDataProvider)) return null;
  return LiveRideSnapshot(
    elapsed: const Duration(minutes: 24, seconds: 38),
    distanceM: 7930,
    speedMps: 6.9,
    avgSpeedMps: 5.4,
    maxSpeedMps: 10.2,
    elevationGainM: 64,
    caloriesKcal: 312,
    route: SampleData.liveRoute,
    gpsAccuracyM: 6,
    online: true,
    batteryPct: 78,
    pendingPoints: 12,
    lastSync: DateTime.now().toUtc().subtract(const Duration(seconds: 8)),
    groupRiders: 5,
  );
});

List<RideRecord> _sampleRides() {
  final now = DateTime.now().toUtc();
  final route = SampleData.loopRoute;
  RideRecord ride(
    String id,
    String title,
    int daysAgo,
    int hour,
    double km,
    int minutes,
    double avgKmh,
    double maxKmh,
    double gain, {
    String? group,
    int? size,
  }) => RideRecord(
    id: id,
    title: title,
    startedAt: DateTime.utc(
      now.year,
      now.month,
      now.day,
      hour,
    ).subtract(Duration(days: daysAgo)),
    distanceM: km * 1000,
    movingTime: Duration(minutes: minutes),
    elapsedTime: Duration(minutes: (minutes * 1.12).round()),
    avgSpeedMps: avgKmh / 3.6,
    maxSpeedMps: maxKmh / 3.6,
    elevationGainM: gain,
    elevationLossM: gain - 4,
    caloriesKcal: (minutes * 9.2).round(),
    route: route,
    elevationProfile: SampleData.loopElevation,
    groupName: group,
    groupSize: size,
  );
  return [
    ride(
      'r1',
      'Cubbon Park morning loop',
      0,
      1,
      18.9,
      52,
      21.8,
      38.4,
      142,
      group: 'Sunrise Riders',
      size: 5,
    ),
    ride(
      'r2',
      'Nandi Hills climb',
      1,
      0,
      34.2,
      104,
      19.7,
      46.1,
      512,
      group: 'Weekend Climbers',
      size: 8,
    ),
    ride('r3', 'MG Road commute', 3, 3, 8.6, 27, 19.1, 31.0, 38),
    ride('r4', 'Ulsoor Lake laps', 4, 1, 21.8, 61, 21.4, 35.6, 86),
    ride('r5', 'Recovery spin', 6, 2, 12.4, 41, 18.1, 26.9, 44),
    ride(
      'r6',
      'Hesaraghatta out-and-back',
      9,
      0,
      56.3,
      168,
      20.1,
      44.8,
      390,
      group: 'Sunday Long Ride',
      size: 12,
    ),
  ];
}
