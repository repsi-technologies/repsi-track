import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/utils/format.dart';
import 'package:repsi_track/features/rides/domain/ride_models.dart';

RideRecord _ride(DateTime at, {double km = 10, int minutes = 30}) => RideRecord(
  id: '$at',
  title: 'Ride',
  startedAt: at,
  distanceM: km * 1000,
  movingTime: Duration(minutes: minutes),
  elapsedTime: Duration(minutes: minutes),
  avgSpeedMps: km * 1000 / (minutes * 60),
  maxSpeedMps: 10,
  elevationGainM: 0,
  elevationLossM: 0,
  route: const [],
);

void main() {
  final now = DateTime.utc(2026, 12, 18, 12);

  test('pace shows minutes and seconds', () {
    expect(Fmt.pace(const Duration(minutes: 3, seconds: 5)), '3:05');
    expect(Fmt.pace(const Duration(minutes: 12, seconds: 40)), '12:40');
    expect(Fmt.pace(Duration.zero), '0:00');
  });

  group('rides per week', () {
    test('averages over the weeks since the first ride', () {
      final rides = [
        for (final d in [28, 21, 20, 10, 3, 1])
          _ride(now.subtract(Duration(days: d))),
      ];
      expect(ridesPerWeek(rides, now), closeTo(1.5, 0.01));
    });

    test('a first ride today is one a week, not seven', () {
      expect(ridesPerWeek([_ride(now)], now), 1);
    });

    test('no rides is zero', () => expect(ridesPerWeek([], now), 0));
  });

  group('average speed', () {
    test('weighs a long ride more than a short one', () {
      final rides = [
        _ride(now, km: 60, minutes: 120), // 30 km/h
        _ride(now, km: 1, minutes: 6), // 10 km/h
      ];
      expect(averageSpeedMps(rides) * 3.6, closeTo(29.05, 0.01));
    });

    test('no moving time is zero', () => expect(averageSpeedMps([]), 0));
  });
}
