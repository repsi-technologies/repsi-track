import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/map/offline_map_store.dart';
import '../../../core/models/geo_point.dart';
import '../../rides/application/network_status.dart';
import '../../road_notes/application/road_notes_providers.dart';
import '../../tracking/application/tracking_providers.dart';
import '../domain/journey.dart';

/// The map saved for a journey, if any.
final offlineMapProvider = FutureProvider.family<OfflineMap?, String>(
  (ref, id) => ref.watch(offlineMapStoreProvider).find(id),
);

/// Downloads in progress: journey id → 0 to 1. Goes on when the rider leaves
/// the screen, not when the app is closed.
final offlineDownloadsProvider =
    NotifierProvider<OfflineDownloads, Map<String, double>>(
      OfflineDownloads.new,
    );

class OfflineDownloads extends Notifier<Map<String, double>> {
  final _running = <String, StreamSubscription<double>>{};

  @override
  Map<String, double> build() {
    ref.onDispose(() {
      for (final s in _running.values) {
        s.cancel();
      }
    });
    return const {};
  }

  /// Ends when the map is saved; throws when it couldn't be. What arrived
  /// stays, so a second try goes on from there.
  Future<void> save(Journey j) async {
    if (state.containsKey(j.id)) return;
    state = {...state, j.id: 0};
    final done = Completer<void>();
    _running[j.id] = ref
        .read(offlineMapStoreProvider)
        .save(j.id, j.route)
        .listen(
          (p) => state = {...state, j.id: p},
          onError: done.completeError,
          onDone: () => done.isCompleted ? null : done.complete(),
          cancelOnError: true,
        );
    try {
      await done.future;
      // What other riders noted along the way goes with the map.
      unawaited(ref.read(roadNotesControllerProvider).along(j.route));
    } finally {
      _running.remove(j.id);
      state = {...state}..remove(j.id);
      ref.invalidate(offlineMapProvider(j.id));
    }
  }

  Future<void> delete(String id) async {
    await ref.read(offlineMapStoreProvider).delete(id);
    ref.invalidate(offlineMapProvider(id));
  }
}

/// During a ride without internet: the style of a saved map around the rider.
/// Null means the usual map.
final offlineStyleProvider = FutureProvider<String?>((ref) async {
  final offline = ref.watch(
    networkStatusProvider.select((n) => n.value?.online == false),
  );
  if (!offline) return null;
  // Looks again about every kilometre, not at every fix.
  final at = ref.watch(
    rideRecorderProvider.select((r) {
      final p = r.lastFix;
      return p == null
          ? null
          : GeoPoint((p.lat * 100).round() / 100, (p.lng * 100).round() / 100);
    }),
  );
  if (at == null) return null;
  return ref.watch(offlineMapStoreProvider).styleFor(at);
});
