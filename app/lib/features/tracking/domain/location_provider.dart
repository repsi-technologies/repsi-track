import 'location_sample.dart';

/// Cadence profiles (docs/04-tracking-and-sync.md → Adaptive cadence).
/// Values are starting points to tune in field tests.
enum TrackingProfile {
  moving(interval: Duration(seconds: 2), distanceFilterM: 5),
  slow(interval: Duration(seconds: 5), distanceFilterM: 5),
  stationary(interval: Duration(seconds: 15), distanceFilterM: 0);

  const TrackingProfile({
    required this.interval,
    required this.distanceFilterM,
  });
  final Duration interval;
  final int distanceFilterM;
}

enum ProviderReadiness {
  ready,
  permissionDenied,
  permissionDeniedForever,
  servicesDisabled,
  deviceUnavailable,
}

/// Any source of location fixes: phone GPS, GPX replay (dev/tests only),
/// or future REPSI hardware. The tracking engine depends only on this.
abstract interface class LocationProvider {
  LocationSource get source;

  Future<ProviderReadiness> checkReadiness();

  /// Starts delivering fixes. Calling again with a new [profile] replaces the
  /// current subscription.
  Stream<LocationSample> start(TrackingProfile profile);

  Future<void> stop();
}
