import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/health_watch_source.dart';
import '../domain/watch_heart_rate.dart';

final healthWatchSourceProvider = Provider<HealthWatchSource>(
  (ref) => HealthWatchSource(),
);

/// Whether watch heart rate can be read, and the one-tap way to allow it.
class WatchLinkNotifier extends AsyncNotifier<WatchLink> {
  @override
  Future<WatchLink> build() => ref.watch(healthWatchSourceProvider).status();

  Future<void> connect() async {
    state = AsyncData(await ref.read(healthWatchSourceProvider).connect());
  }

  /// After the rider comes back from installing Health Connect or Settings.
  void recheck() => ref.invalidateSelf();
}

final watchLinkProvider = AsyncNotifierProvider<WatchLinkNotifier, WatchLink>(
  WatchLinkNotifier.new,
);

/// The ride's time window, used to pick the watch's readings.
typedef RideWindow = ({DateTime from, DateTime to});

/// Heart rate over one ride from the rider's watch; null when not connected
/// or the watch hasn't synced readings for that time yet.
final rideHeartRateProvider =
    FutureProvider.family<WatchHeartRate?, RideWindow>((ref, w) async {
      final link = await ref.watch(watchLinkProvider.future);
      if (link != WatchLink.connected) return null;
      final readings = await ref
          .watch(healthWatchSourceProvider)
          .heartRate(w.from, w.to);
      return WatchHeartRate.summarize(readings, w.from, w.to);
    });
