import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/tracking/domain/location_sample.dart';
import 'package:repsi_track/features/tracking/domain/point_filter.dart';
import 'package:repsi_track/features/tracking/domain/ride_metrics.dart';
import 'package:repsi_track/features/tracking/domain/track_point.dart';

/// Distance measured over [seconds] at a true speed of [v] m/s, averaged over
/// 20 rides. The error wanders slowly (30 s), as it does on phones: standing
/// still, the dot drifts around instead of jumping on every fix.
double measured(double accuracy, double v, int seconds, {bool speed = true}) {
  var total = 0.0;
  const rides = 20;
  for (var seed = 0; seed < rides; seed++) {
    final r = Random(seed);
    double gauss() =>
        sqrt(-2 * log(1 - r.nextDouble())) * cos(2 * pi * r.nextDouble());
    const filter = PointFilter();
    final m = RideMetrics();
    final t0 = DateTime.utc(2026, 12, 23, 6);
    // Accuracy is a 68% radius: about 1.5 times the error per axis.
    final sigma = accuracy / 1.5;
    final keep = exp(-2 / 30);
    final fresh = sigma * sqrt(1 - keep * keep);
    var ex = gauss() * sigma, ey = gauss() * sigma;
    for (var t = 0; t <= seconds; t += 2) {
      ex = keep * ex + fresh * gauss();
      ey = keep * ey + fresh * gauss();
      final s = LocationSample(
        lat: 11 + ey / 111195,
        lng: 77 + (v * t + ex) / (111195 * cos(11 * pi / 180)),
        accuracyM: accuracy,
        timestampUtc: t0.add(Duration(seconds: t)),
        source: LocationSource.phone,
        speedMps: speed ? max(0, v + gauss() * 0.2) : null,
      );
      if (filter.check(s, m.last) == null) m.add(TrackPoint.fromSample(s));
    }
    total += m.distanceM;
  }
  return total / rides;
}

void main() {
  test('a ride is as long as it was, with good and with poor GPS', () {
    for (final speed in [true, false]) {
      for (final accuracy in [4.0, 8.0, 12.0, 20.0]) {
        for (final v in [3.0, 6.0]) {
          final d = measured(accuracy, v, 1000, speed: speed);
          printOnFailure('±$accuracy m, $v m/s, speed $speed: $d');
          final most = accuracy > 15 ? 0.1 : 0.06;
          expect(d, closeTo(v * 1000, v * 1000 * most));
        }
      }
    }
  });

  test('ten minutes at a stop add next to nothing', () {
    for (final accuracy in [4.0, 8.0, 12.0, 20.0]) {
      final d = measured(accuracy, 0, 600);
      printOnFailure('±$accuracy m: $d');
      expect(d, lessThan(120));
    }
  });
}
