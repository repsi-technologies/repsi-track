import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../../core/preview/sample_data.dart';
import '../../../core/utils/ids.dart';
import '../../rides/application/network_status.dart';
import '../../rides/application/rides_providers.dart';
import '../data/journey_cache.dart';
import '../data/routes_repository.dart';
import '../domain/journey.dart';

final routePlannerProvider = Provider<RoutePlannerApi?>((ref) {
  final c = ref.watch(supabaseClientProvider);
  return c == null ? null : RoutePlannerApi(c);
});

final popularRoutesRepositoryProvider = Provider<PopularRoutesRepository?>((
  ref,
) {
  final c = ref.watch(supabaseClientProvider);
  return c == null ? null : PopularRoutesRepository(c);
});

final journeyRepositoryProvider = Provider<JourneyRepository?>((ref) {
  final c = ref.watch(supabaseClientProvider);
  return c == null ? null : JourneyRepository(c);
});

/// A box on the map, rounded so nearby views share one request.
typedef GeoBox = ({double south, double west, double north, double east});

GeoBox boxAround(List<GeoPoint> pts, {double padDeg = 0.02}) {
  var s = 90.0, w = 180.0, n = -90.0, e = -180.0;
  for (final p in pts) {
    if (p.lat < s) s = p.lat;
    if (p.lat > n) n = p.lat;
    if (p.lng < w) w = p.lng;
    if (p.lng > e) e = p.lng;
  }
  double r(double v) => (v * 100).roundToDouble() / 100;
  return (
    south: r(s - padDeg),
    west: r(w - padDeg),
    north: r(n + padDeg),
    east: r(e + padDeg),
  );
}

/// Popular cells in a box; empty offline or signed out.
final popularCellsProvider =
    FutureProvider.family<({List<PopularCell> cells, double cellDeg}), GeoBox>((
      ref,
      box,
    ) async {
      final repo = ref.watch(popularRoutesRepositoryProvider);
      if (repo == null) return (cells: const <PopularCell>[], cellDeg: 0.0);
      return repo.cells(
        south: box.south,
        west: box.west,
        north: box.north,
        east: box.east,
      );
    });

/// The rider's active journeys and those of their groups.
final journeysProvider = FutureProvider<List<Journey>>((ref) async {
  final repo = ref.watch(journeyRepositoryProvider);
  if (repo == null || ref.watch(currentUserIdProvider) == null) {
    return ref.watch(previewDataProvider) ? [_sampleJourney()] : const [];
  }
  final user = ref.watch(currentUserIdProvider)!;
  final cache = ref.watch(journeyCacheProvider);
  try {
    final list = await repo.list();
    await cache.write(user, list);
    return list;
  } catch (_) {
    // No signal where the day starts: the route is still there to follow.
    final kept = await cache.read(user);
    if (kept == null || !ref.mounted) rethrow;
    ref.listen(networkStatusProvider.select((n) => n.value?.online), (
      _,
      online,
    ) {
      if (online ?? false) ref.invalidateSelf();
    });
    return kept;
  }
});

final journeyCacheProvider = Provider<JourneyCache>((ref) => JourneyCache());

final journeyByIdProvider = Provider.family<Journey?, String>((ref, id) {
  for (final j in ref.watch(journeysProvider).value ?? const <Journey>[]) {
    if (j.id == id) return j;
  }
  return null;
});

/// This rider's progress, worked out on the phone from their own rides,
/// so it shows offline too.
final journeyProgressProvider = Provider.family<JourneyProgress?, String>((
  ref,
  id,
) {
  final j = ref.watch(journeyByIdProvider(id));
  if (j == null) return null;
  final rides = ref.watch(rideHistoryProvider).value ?? const [];
  return JourneyProgress(
    journey: j,
    riddenM: riddenFor(j, [
      for (final r in rides)
        (
          startedAt: r.startedAt,
          distanceM: r.distanceM,
          track: [for (final part in r.route.parts) ...part],
        ),
    ]),
    today: ref.watch(clockProvider)().toLocal(),
  );
});

/// Everyone's progress on a group journey, from the server.
final journeyMembersProvider =
    FutureProvider.family<List<JourneyMemberProgress>, String>((ref, id) async {
      final repo = ref.watch(journeyRepositoryProvider);
      final j = ref.watch(journeyByIdProvider(id));
      if (repo == null || j?.groupId == null) return const [];
      return repo.progress(id);
    });

final journeyControllerProvider = Provider<JourneyController>(
  JourneyController.new,
);

class JourneyController {
  JourneyController(this._ref);
  final Ref _ref;

  String newJourneyId() => newId();

  Future<void> save(Journey j) async {
    final repo = _ref.read(journeyRepositoryProvider);
    if (repo == null) throw StateError('Not signed in');
    await repo.save(j);
    _ref.invalidate(journeysProvider);
  }

  Future<void> end(String id) async {
    final repo = _ref.read(journeyRepositoryProvider);
    if (repo == null) return;
    await repo.end(id);
    _ref.invalidate(journeysProvider);
  }
}

Journey _sampleJourney() {
  final now = DateTime.now();
  final route = SampleData.loopRoute;
  return Journey(
    id: 'j1',
    name: 'Coimbatore to Chennai',
    from: const GeoPlace(
      label: 'Coimbatore, Tamil Nadu, India',
      point: GeoPoint(11.0168, 76.9558),
    ),
    to: const GeoPlace(
      label: 'Chennai, Tamil Nadu, India',
      point: GeoPoint(13.0827, 80.2707),
    ),
    route: route,
    distanceM: 506000,
    startsOn: now.subtract(const Duration(days: 2)),
    finishBy: now.add(const Duration(days: 4)),
    groupName: 'Sunday Long Ride',
    groupId: 'preview',
  );
}
