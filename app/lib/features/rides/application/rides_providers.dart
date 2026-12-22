import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/route_line.dart';
import '../../../core/preview/sample_data.dart';
import '../../../core/db/app_database.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../sync/application/sync_controller.dart';
import '../data/local_ride_mapper.dart';
import '../data/ride_history_repository.dart';
import '../domain/ride_models.dart';

final _log = Logger('rides');

/// Finished rides recorded on this device, newest first.
final finishedLocalRidesProvider = StreamProvider<List<LocalRide>>((ref) {
  if (!ref.watch(recordingSupportedProvider)) return Stream.value(const []);
  return ref
      .watch(localRideStoreProvider)
      .watchFinished(ref.watch(currentUserIdProvider));
});

/// Finished rides on the server. Empty when offline, signed out or on a
/// build without backend — history then shows this phone's rides only.
final remoteRideHistoryProvider = FutureProvider<List<RideRecord>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  if (client == null || ref.watch(currentUserIdProvider) == null) {
    return const [];
  }
  // Refetch after uploads so a just-synced ride's server copy is known. Not
  // during a ride: uploads are frequent then and change no finished ride.
  if (!ref.watch(rideRecorderProvider.select((r) => r.active))) {
    ref.watch(syncControllerProvider.select((s) => s.lastSyncAt));
  }
  try {
    return await RideHistoryRepository(client).fetch();
  } catch (e) {
    _log.info('server ride history unavailable: $e');
    return const [];
  }
});

final _localRecordsProvider = Provider<Map<(String, DateTime), RideRecord>>(
  (ref) => {},
);

/// Ride history: rides on this phone (full detail), plus finished rides
/// only the server has. Dev builds with no rides show samples; prod shows
/// the empty state.
final rideHistoryProvider = FutureProvider<List<RideRecord>>((ref) async {
  final rows = await ref.watch(finishedLocalRidesProvider.future);
  // Not awaited: this phone's rides show at once, server-only ones join
  // when (if) the fetch returns.
  final remote = ref.watch(remoteRideHistoryProvider).value ?? const [];
  final store = ref.read(localRideStoreProvider);
  // Each upload reports the ride table as changed. A finished ride is worked
  // out once: one of several days has hundreds of thousands of points.
  final known = ref.read(_localRecordsProvider);
  final local = [
    for (final r in rows)
      known[(r.id, r.updatedAt)] ??= rideRecordFromLocal(
        r,
        await store.points(r.id),
      ),
  ];
  final ids = {for (final r in local) r.id};
  final all = [
    ...local,
    for (final r in remote)
      if (!ids.contains(r.id)) r,
  ]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  if (all.isNotEmpty) return all;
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

/// This week (Monday–Sunday, local time) from ride history.
final weeklyStatsProvider = Provider<WeeklyStats?>((ref) {
  final rides = ref.watch(rideHistoryProvider).value ?? const <RideRecord>[];
  if (rides.isEmpty) return null;
  return weeklyStatsFor(rides, ref.watch(clockProvider)().toLocal());
});

final rideBestsProvider = Provider<RideBests>(
  (ref) => bestsOf(ref.watch(rideHistoryProvider).value ?? const []),
);

/// Kilometres per month for the last 6 months, oldest first.
final monthlyKmProvider = Provider<List<double>>((ref) {
  final rides = ref.watch(rideHistoryProvider).value ?? const <RideRecord>[];
  if (rides.isEmpty) return const [];
  final now = ref.watch(clockProvider)().toLocal();
  final km = List<double>.filled(6, 0);
  for (final r in rides) {
    final t = r.startedAt.toLocal();
    final ago = (now.year - t.year) * 12 + now.month - t.month;
    if (ago >= 0 && ago < 6) km[5 - ago] += r.distanceM / 1000;
  }
  return km;
});

WeeklyStats weeklyStatsFor(List<RideRecord> rides, DateTime nowLocal) {
  final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final km = List<double>.filled(7, 0);
  var count = 0;
  var moving = Duration.zero;
  var climb = 0.0;
  for (final r in rides) {
    final t = r.startedAt.toLocal();
    final day = DateTime(t.year, t.month, t.day).difference(monday).inDays;
    if (day < 0 || day > 6 || !r.hasDistance) continue;
    km[day] += r.distanceM / 1000;
    count++;
    moving += r.movingTime;
    climb += r.elevationGainM;
  }
  return WeeklyStats(
    dayLabels: const ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    dayKm: km,
    totalKm: km.fold(0, (a, b) => a + b),
    rides: count,
    movingTime: moving,
    elevationM: climb,
  );
}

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
    route: RouteLine.through(SampleData.liveRoute),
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
  final route = RouteLine.through(SampleData.loopRoute);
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

/// Names rides and sets their bike: on this phone first (uploaded with the ride, works offline),
/// or straight on the server for a ride only the server has.
final rideEditorProvider = Provider<RideEditor>(RideEditor.new);

class RideEditor {
  RideEditor(this._ref);
  final Ref _ref;

  /// [raw] as typed; blank removes the name. Throws when a server-only ride
  /// can't be reached.
  Future<void> rename(String rideId, String? raw) async {
    final name = cleanRideName(raw);
    final store = _ref.read(localRideStoreProvider);
    if (await store.has(rideId)) {
      await store.rename(rideId, name, _ref.read(clockProvider)());
      unawaited(_ref.read(syncControllerProvider.notifier).syncNow());
      return;
    }
    final client = _ref.read(supabaseClientProvider);
    if (client == null) throw StateError('Not signed in');
    await RideHistoryRepository(client).rename(rideId, name);
    _ref.invalidate(remoteRideHistoryProvider);
  }

  /// Which bike a ride was on; null for none.
  Future<void> setBike(String rideId, String? bikeId) async {
    final store = _ref.read(localRideStoreProvider);
    if (await store.has(rideId)) {
      await store.setBike(rideId, bikeId, _ref.read(clockProvider)());
      unawaited(_ref.read(syncControllerProvider.notifier).syncNow());
      return;
    }
    final client = _ref.read(supabaseClientProvider);
    if (client == null) throw StateError('Not signed in');
    await RideHistoryRepository(client).setBike(rideId, bikeId);
    _ref.invalidate(remoteRideHistoryProvider);
  }
}
