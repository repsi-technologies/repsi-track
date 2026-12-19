import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/tracking/domain/ride_metrics.dart';
import 'package:repsi_track/features/tracking/domain/track_point.dart';

import 'track_helpers.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 18, 6);
  TrackPoint at(
    int s, {
    double north = 0,
    double acc = 5,
    double? alt,
    double? speed,
  }) => TrackPoint.fromSample(
    fixAt(
      t0.add(Duration(seconds: s)),
      northM: north,
      accuracyM: acc,
      altitudeM: alt,
      speedMps: speed,
    ),
  );

  test('distance, moving time and average speed', () {
    final m = RideMetrics();
    for (var i = 0; i <= 10; i++) {
      m.add(at(i * 2, north: i * 10.0)); // 5 m/s for 20 s
    }
    expect(m.distanceM, closeTo(100, 0.5));
    expect(m.movingTime, const Duration(seconds: 20));
    expect(m.avgSpeedMps, closeTo(5, 0.05));
    expect(m.pointCount, 11);
  });

  test('standing still is not moving time', () {
    final m = RideMetrics()
      ..add(at(0))
      ..add(at(10, north: 2)); // 0.2 m/s
    expect(m.movingTime, Duration.zero);
    expect(m.distanceM, closeTo(2, 0.1));
  });

  test('stationary jitter with poor accuracy adds no distance', () {
    final m = RideMetrics()
      ..add(at(0, acc: 20))
      ..add(at(2, north: 12, acc: 20))
      ..add(at(4, north: 3, acc: 20));
    expect(m.distanceM, 0);
  });

  test('a pause gap is not ridden distance', () {
    final m = RideMetrics()
      ..add(at(0))
      ..add(at(2, north: 10))
      ..add(at(600, north: 3000), newSegment: true)
      ..add(at(602, north: 3010));
    expect(m.distanceM, closeTo(20, 0.2));
    expect(m.movingTime, const Duration(seconds: 4));
  });

  test('a long gap without fixes cannot push the average over the top', () {
    final m = RideMetrics();
    // 5 m/s for 40 s, ten minutes without a fix (coffee, then 300 m on), and
    // 5 m/s again.
    for (var i = 0; i <= 20; i++) {
      m.add(at(i * 2, north: i * 10.0, speed: 5));
    }
    for (var i = 0; i <= 20; i++) {
      m.add(at(640 + i * 2, north: 500 + i * 10.0, speed: 5));
    }
    expect(m.distanceM, closeTo(700, 3));
    expect(m.avgSpeedMps, closeTo(5, 0.1));
    expect(m.avgSpeedMps, lessThanOrEqualTo(m.maxSpeedMps + 0.1));
    expect(m.movingTime.inSeconds, closeTo(140, 2));
  });

  test('max speed ignores a single spike (3-point median)', () {
    final m = RideMetrics();
    final speeds = [5.0, 6.0, 30.0, 6.5, 6.0];
    for (var i = 0; i < speeds.length; i++) {
      m.add(at(i * 2, north: i * 12.0, speed: speeds[i]));
    }
    expect(m.maxSpeedMps, 6.5);
  });

  test('elevation counts sustained climbs, not GPS noise', () {
    final m = RideMetrics();
    // ±2 m noise around 900 m: no gain or loss.
    for (var i = 0; i < 30; i++) {
      m.add(at(i * 2, north: i * 10.0, alt: 900 + (i.isEven ? 2 : -2)));
    }
    expect(m.elevationGainM, 0);
    expect(m.elevationLossM, 0);
    // Then a steady 30 m climb.
    for (var i = 30; i < 90; i++) {
      m.add(at(i * 2, north: i * 10.0, alt: 900 + (i - 30) * 0.5));
    }
    expect(m.elevationGainM, inInclusiveRange(20, 30));
    expect(m.elevationLossM, 0);
  });

  test('a jump no bike can make is a GPS correction, not a climb', () {
    final m = RideMetrics();
    // Phones often report 0 m until the satellites agree.
    for (var i = 0; i < 5; i++) {
      m.add(at(i * 2, north: i * 10.0, alt: 0));
    }
    for (var i = 5; i < 60; i++) {
      m.add(at(i * 2, north: i * 10.0, alt: 930));
    }
    expect(m.elevationGainM, 0);
    // And back, as when leaving a tunnel.
    for (var i = 60; i < 90; i++) {
      m.add(at(i * 2, north: i * 10.0, alt: 870));
    }
    expect(m.elevationLossM, 0);
    // A steep descent at 70 km/h still counts: 2 m down every second.
    for (var i = 90; i < 120; i++) {
      m.add(at(i * 2, north: i * 10.0, alt: 870 - (i - 89) * 4));
    }
    expect(m.elevationLossM, greaterThan(50));
  });

  test('the elevation chart has no cliff where the GPS corrected itself', () {
    final heights = [
      for (final (i, h) in [0.0, 0.0, 900.0, 910.0, 905.0].indexed)
        (t0.add(Duration(seconds: i * 2)), h),
    ];
    expect(levelAltitudes(heights), [900, 900, 900, 910, 905]);
    expect(levelAltitudes(const []), isEmpty);
  });

  test('calories need a weight and use MET by speed', () {
    expect(
      estimateCalories(
        weightKg: null,
        distanceM: 20000,
        movingTime: const Duration(hours: 1),
      ),
      isNull,
    );
    // 20 km/h → MET 8 × 70 kg × 1 h = 560 kcal.
    expect(
      estimateCalories(
        weightKg: 70,
        distanceM: 20000,
        movingTime: const Duration(hours: 1),
      ),
      560,
    );
  });

  test('active time subtracts pauses', () {
    final pauses = [
      PauseSpan(
        t0.add(const Duration(minutes: 10)),
        t0.add(const Duration(minutes: 15)),
      ),
      PauseSpan(t0.add(const Duration(minutes: 50))),
    ];
    expect(
      activeTime(t0, t0.add(const Duration(minutes: 60)), pauses),
      const Duration(minutes: 45),
    );
  });
}
