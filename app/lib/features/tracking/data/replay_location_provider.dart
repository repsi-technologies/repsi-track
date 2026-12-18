import 'dart:async';

import '../domain/location_provider.dart';
import '../domain/location_sample.dart';

/// Plays back a recorded track. Dev flavor and tests only — never wired up
/// in production builds (CLAUDE.md).
class ReplayLocationProvider implements LocationProvider {
  ReplayLocationProvider(this.track, {this.speedup = 1});

  /// Fixes in time order; timestamps are shifted to "now" when played.
  final List<LocationSample> track;

  /// 10 = ten times real time.
  final double speedup;

  Timer? _timer;

  @override
  LocationSource get source => LocationSource.replay;

  @override
  Future<ProviderReadiness> checkReadiness() async => ProviderReadiness.ready;

  @override
  Stream<LocationSample> start(TrackingProfile profile) {
    _timer?.cancel();
    late final StreamController<LocationSample> c;
    var i = 0;
    final t0 = track.isEmpty ? null : track.first.timestampUtc;
    final wall0 = DateTime.now().toUtc();
    void next() {
      if (i >= track.length) {
        c.close();
        return;
      }
      final s = track[i++];
      c.add(
        LocationSample(
          lat: s.lat,
          lng: s.lng,
          accuracyM: s.accuracyM,
          timestampUtc: wall0.add(s.timestampUtc.difference(t0!)),
          source: LocationSource.replay,
          altitudeM: s.altitudeM,
          speedMps: s.speedMps,
          headingDeg: s.headingDeg,
        ),
      );
      if (i < track.length) {
        final gap = track[i].timestampUtc.difference(s.timestampUtc);
        _timer = Timer(gap * (1 / speedup), next);
      }
    }

    c = StreamController<LocationSample>(
      onListen: next,
      onCancel: () => _timer?.cancel(),
    );
    return c.stream;
  }

  @override
  Future<void> stop() async => _timer?.cancel();
}
