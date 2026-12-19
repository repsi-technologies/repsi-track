import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/di/providers.dart';
import '../../../core/models/route_line.dart';
import '../../profile/application/profile_providers.dart';
import '../data/geolocator_location_provider.dart';
import '../data/local_ride_store.dart';
import '../domain/location_provider.dart';
import '../domain/point_filter.dart';
import '../domain/route_builder.dart';
import 'ride_recorder.dart';

/// Phone GPS in every build. Tests override this with a fake or replay.
final locationProviderProvider = Provider<LocationProvider>(
  (ref) => const GeolocatorLocationProvider(),
);

/// Mock locations are accepted only in dev builds (CLAUDE.md).
final pointFilterProvider = Provider<PointFilter>(
  (ref) => PointFilter(allowMocked: Env.isDev),
);

final localRideStoreProvider = Provider<LocalRideStore>(
  (ref) => LocalRideStore(ref.watch(appDatabaseProvider)),
);

/// Rider weight for calorie estimates; null hides calories.
final riderWeightProvider = Provider<double?>(
  (ref) => ref.watch(myProfileProvider).value?.weightKg,
);

/// Rides are recorded where the local database runs: phones and desktop
/// apps. The web app is for account, groups and settings.
final recordingSupportedProvider = Provider<bool>((ref) => !kIsWeb);

final rideRecorderProvider = NotifierProvider<RideRecorder, RecorderState>(
  RideRecorder.new,
);

/// The line of the ride in progress. Only worked out while a map shows it.
final liveRouteProvider = Provider.autoDispose<RouteLine>((ref) {
  final lines = ref.watch(_liveLinesProvider);
  // The track grows in place; its length says when it changed.
  ref.watch(
    rideRecorderProvider.select((s) => (s.rideId, s.track.length, s.pauses)),
  );
  final ride = ref.read(rideRecorderProvider);
  return lines.build(ride.rideId, ride.track, ride.pauses);
});

/// Outlives the map, so opening it late in a long ride is quick.
final _liveLinesProvider = Provider<GrowingRouteLine>(
  (ref) => GrowingRouteLine(),
);

/// Lets a record attempt pick up again when the app comes back on screen.
final rideForegroundProvider = Provider<void>((ref) {
  final lifecycle = AppLifecycleListener(
    onResume: () => ref.read(rideRecorderProvider.notifier).onForeground(),
  );
  ref.onDispose(lifecycle.dispose);
});

/// Recovers an unfinished ride once per app run (watched by Home, which is
/// always in the foreground when it builds).
final rideRecoveryProvider = FutureProvider<bool>((ref) async {
  if (!ref.watch(recordingSupportedProvider)) return false;
  return ref.read(rideRecorderProvider.notifier).restore();
});
