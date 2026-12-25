import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/ids.dart';
import '../../rides/application/rides_providers.dart';
import '../data/bike_store.dart';
import '../data/bike_sync.dart';
import '../domain/bike.dart';
import '../domain/bike_service.dart';

final _log = Logger('bikes');

const _sampleBikes = [
  Bike(
    id: 'b1',
    type: BikeKind.road,
    brand: 'Giant',
    model: 'TCR Advanced',
    nickname: 'Blackbird',
    isDefault: true,
  ),
  Bike(id: 'b2', type: BikeKind.mtb, brand: 'Trek', model: 'Marlin 7'),
];

final bikeStoreProvider = Provider<BikeStore>(
  (ref) => BikeStore(ref.watch(appDatabaseProvider)),
);

/// The signed-in rider's bikes, default first. Dev builds with an empty
/// garage show two samples.
final bikesProvider = StreamProvider<List<Bike>>((ref) {
  final user = ref.watch(currentUserIdProvider);
  if (user == null) {
    return Stream.value(
      ref.watch(previewDataProvider) ? _sampleBikes : const [],
    );
  }
  // Bikes added on another phone or before a reinstall.
  Future.microtask(() => ref.read(bikeControllerProvider).sync());
  return ref
      .watch(bikeStoreProvider)
      .watch(user)
      .map((rows) => [for (final r in rows) bikeFromLocal(r)]);
});

final defaultBikeProvider = Provider<Bike?>((ref) {
  final bikes = ref.watch(bikesProvider).value ?? const [];
  for (final b in bikes) {
    if (b.isDefault) return b;
  }
  return bikes.isEmpty ? null : bikes.first;
});

final bikeByIdProvider = Provider.family<Bike?, String?>((ref, id) {
  if (id == null) return null;
  for (final b in ref.watch(bikesProvider).value ?? const <Bike>[]) {
    if (b.id == id) return b;
  }
  return null;
});

/// Metres ridden on each bike, from the ride history.
final metresPerBikeProvider = Provider<Map<String, double>>((ref) {
  final rides = ref.watch(rideHistoryProvider).value ?? const [];
  return metresPerBike([for (final r in rides) (r.bikeId, r.distanceM)]);
});

/// Every reminder of a bike, counted from the ride history (ADR-033).
final bikeServiceProvider = Provider.family<List<ServiceStatus>, String>((
  ref,
  id,
) {
  final bike = ref.watch(bikeByIdProvider(id));
  if (bike == null) return const [];
  final rides = ref.watch(rideHistoryProvider).value ?? const [];
  return serviceStatus(bike.service, [
    for (final r in rides)
      if (r.bikeId == id) (r.startedAt, r.distanceM),
  ]);
});

/// What a bike needs now: "Oil the chain", or null.
final bikeDueProvider = Provider.family<String?, String>((ref, id) {
  final due = ref.watch(bikeServiceProvider(id)).where((s) => s.due).toList();
  if (due.isEmpty) return null;
  final more = due.length - 1;
  return more == 0 ? due.first.kind.label : '${due.first.kind.label}, +$more';
});

final bikeControllerProvider = Provider<BikeController>(BikeController.new);

/// Changes to the garage. Every change lands on this phone first and goes
/// to the server in the background.
class BikeController {
  BikeController(this._ref);
  final Ref _ref;

  BikeStore get _store => _ref.read(bikeStoreProvider);
  String? get _user => _ref.read(currentUserIdProvider);
  DateTime _now() => _ref.read(clockProvider)();

  /// A new bike's id.
  String newBikeId() => newId();

  Future<void> save(
    Bike bike, {
    Uint8List? photo,
    bool removePhoto = false,
  }) async {
    final user = _user;
    if (user == null) return;
    await _store.save(
      user,
      bike,
      _now(),
      photo: photo,
      removePhoto: removePhoto,
    );
    unawaited(sync());
  }

  Future<void> saveService(String id, ServicePlan plan) async {
    if (_user == null) return;
    await _store.saveService(id, plan, _now());
    unawaited(sync());
  }

  Future<void> setDefault(String id) async {
    final user = _user;
    if (user == null) return;
    await _store.setDefault(user, id, _now());
    unawaited(sync());
  }

  Future<void> remove(String id) async {
    final user = _user;
    if (user == null) return;
    await _store.remove(user, id, _now());
    unawaited(sync());
  }

  Future<void>? _running;

  /// Upload and fetch. Quietly does nothing offline.
  Future<void> sync() => _running ??= _sync().whenComplete(() {
    _running = null;
  });

  Future<void> _sync() async {
    final user = _user;
    final client = _ref.read(supabaseClientProvider);
    if (user == null || client == null) return;
    try {
      await BikeSync(client, _store).run(user);
    } catch (e) {
      _log.info('bike sync later: $e');
    }
  }
}
