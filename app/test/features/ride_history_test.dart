import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/rides/data/ride_history_repository.dart';

void main() {
  test('server history row maps to a ride with its route', () {
    final r = RideHistoryRepository.rideRecordFromRow({
      'id': '0193f0e2-0000-7000-8000-000000000001',
      'started_at': '2026-12-18T01:30:00+00:00', // 07:00 IST
      'ended_at': '2026-12-18T02:30:00+00:00',
      'distance_m': 21500.5,
      'moving_time_s': 3300,
      'elapsed_time_s': 3600,
      'avg_speed_mps': 6.5,
      'max_speed_mps': 11.2,
      'elevation_gain_m': 120,
      'elevation_loss_m': 118,
      'calories_kcal': null,
      'route_geojson': '{"type":"LineString","coordinates":[[77.59,12.97],[77.5901,12.9712]]}',
    });
    expect(r.distanceM, 21500.5);
    expect(r.movingTime, const Duration(minutes: 55));
    expect(r.elapsedTime, const Duration(hours: 1));
    expect(r.caloriesKcal, isNull);
    expect(r.route.points, hasLength(2));
    expect(r.route.start!.lat, 12.97, reason: 'GeoJSON is lng,lat');
    expect(r.route.start!.lng, 77.59);
    expect(r.startedAt.isUtc, isTrue);
  });

  test('missing or odd geometry gives an empty route', () {
    expect(RideHistoryRepository.routeFromGeoJson(null), isEmpty);
    expect(
      RideHistoryRepository.routeFromGeoJson(
        '{"type":"Point","coordinates":[77.59,12.97]}',
      ),
      isEmpty,
    );
  });
}
