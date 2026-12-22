import 'dart:convert';

import '../../../core/db/app_database.dart';
import '../../tracking/data/local_ride_store.dart';
import '../../tracking/domain/ride_metrics.dart';
import '../../tracking/domain/ride_summary.dart';
import '../../tracking/domain/route_builder.dart';
import '../../tracking/domain/track_point.dart';
import '../domain/ride_models.dart';

/// A finished local ride as history/summary/analytics show it.
RideRecord rideRecordFromLocal(LocalRide row, List<TrackPoint> points) {
  final s = row.summaryJson == null
      ? null
      : RideSummary.fromJson(
          jsonDecode(row.summaryJson!) as Map<String, dynamic>,
        );
  final started = row.startedAt.toUtc();
  return RideRecord(
    id: row.id,
    title: row.title ?? row.attempt ?? RideRecord.untitled,
    name: row.title,
    bikeId: row.bikeId,
    startedAt: started,
    distanceM: s?.distanceM ?? 0,
    movingTime: s?.movingTime ?? Duration.zero,
    elapsedTime: s?.elapsedTime ?? Duration.zero,
    avgSpeedMps: s?.avgSpeedMps ?? 0,
    maxSpeedMps: s?.maxSpeedMps ?? 0,
    elevationGainM: s?.elevationGainM ?? 0,
    elevationLossM: s?.elevationLossM ?? 0,
    caloriesKcal: s?.caloriesKcal,
    route: GrowingRouteLine().build(
      row.id,
      points,
      LocalRideStore.decodePauses(row.pausesJson),
    ),
    attempt: row.attempt,
    onThisPhone: true,
    elevationProfile: _thin(
      levelAltitudes([
        for (final p in points)
          if (p.altitudeM != null) (p.timeUtc, p.altitudeM!),
      ]),
      60,
    ),
  );
}

/// Keeps at most [max] evenly spaced items, always including the last one.
List<T> _thin<T>(List<T> items, int max) {
  if (items.length <= max) return items;
  final step = items.length / max;
  return [
    for (var i = 0; i < max - 1; i++) items[(i * step).floor()],
    items.last,
  ];
}
