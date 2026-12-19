import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../tracking/application/location_access_providers.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../tracking/domain/location_access.dart';

enum GpsState { ready, weak, off, notAllowed }

class GpsReadiness {
  const GpsReadiness(this.state, {this.accuracyM});
  final GpsState state;
  final double? accuracyM;
}

/// One look at the GPS for Home, so the rider knows before tapping Start.
/// Never asks for permission. Null where rides aren't recorded.
final gpsReadinessProvider = FutureProvider.autoDispose<GpsReadiness?>((
  ref,
) async {
  if (!ref.watch(recordingSupportedProvider)) return null;
  final loc = ref.read(locationAccessServiceProvider);
  final access = await loc.check();
  if (access == LocationAccess.unsupported) return null;
  if (access != LocationAccess.granted) {
    return const GpsReadiness(GpsState.notAllowed);
  }
  if (await loc.servicesEnabled() == false) {
    return const GpsReadiness(GpsState.off);
  }
  try {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return GpsReadiness(
      p.accuracy <= 25 ? GpsState.ready : GpsState.weak,
      accuracyM: p.accuracy,
    );
  } catch (_) {
    return const GpsReadiness(GpsState.weak);
  }
});
