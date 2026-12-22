import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    final p = await loc.currentPosition(const Duration(seconds: 12));
    return GpsReadiness(
      p.accuracyM <= 25 ? GpsState.ready : GpsState.weak,
      accuracyM: p.accuracyM,
    );
  } catch (_) {
    return const GpsReadiness(GpsState.weak);
  }
});
