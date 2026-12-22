import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/features/routes/data/routes_repository.dart';
import 'package:repsi_track/features/routes/domain/journey.dart';

void main() {
  // Coimbatore → Chennai, roughly, as a three-point line.
  const cbe = GeoPoint(11.0168, 76.9558);
  const salem = GeoPoint(11.6643, 78.1460);
  const chennai = GeoPoint(13.0827, 80.2707);
  const line = [cbe, salem, chennai];

  Journey journey({DateTime? start, DateTime? end}) => Journey(
    id: 'j',
    name: 'Coimbatore to Chennai',
    from: const GeoPlace(label: 'Coimbatore, Tamil Nadu, India', point: cbe),
    to: const GeoPlace(label: 'Chennai, Tamil Nadu, India', point: chennai),
    route: line,
    distanceM: 500000,
    startsOn: start ?? DateTime(2026, 12, 20),
    finishBy: end ?? DateTime(2026, 12, 24),
  );

  JourneyRide ride(DateTime t, double km, List<GeoPoint> track) =>
      (startedAt: t.toUtc(), distanceM: km * 1000, track: track);

  group('distanceToLineM', () {
    test('a point on the line is 0, one 1 km north is about 1 km', () {
      expect(distanceToLineM(salem, line), lessThan(1));
      // East–west line: 0.009° north is about 1 km away.
      const flat = [GeoPoint(11, 77), GeoPoint(11, 78)];
      expect(
        distanceToLineM(const GeoPoint(11.009, 77.5), flat),
        closeTo(995, 15),
      );
    });
  });

  group('riddenFor', () {
    test('counts rides along the route from the first day on', () {
      final j = journey();
      final along = [cbe, GeoPoint(11.2, 77.3), GeoPoint(11.4, 77.7)];
      final elsewhere = [
        const GeoPoint(12.97, 77.59),
        const GeoPoint(13, 77.7),
      ];
      final m = riddenFor(j, [
        ride(DateTime(2026, 12, 20, 6), 120, along),
        ride(DateTime(2026, 12, 21, 6), 80, along),
        ride(DateTime(2026, 12, 19, 6), 50, along), // before the start
        ride(DateTime(2026, 12, 21, 18), 30, elsewhere), // Bengaluru loop
      ]);
      expect(m, 200000);
    });
    test('never more than the journey', () {
      expect(
        riddenFor(journey(), [ride(DateTime(2026, 12, 20, 6), 900, line)]),
        500000,
      );
    });
  });

  group('JourneyProgress', () {
    test('remaining, days left and the daily distance', () {
      final p = JourneyProgress(
        journey: journey(),
        riddenM: 200000,
        today: DateTime(2026, 12, 22, 9),
      );
      expect(p.remainingM, 300000);
      expect(p.daysLeft, 3, reason: '22, 23 and 24 December');
      expect(p.totalDays, 5);
      expect(p.dailyNeededM, 100000);
      // Even pace by the end of the 22nd: 3 of 5 days = 300 km.
      expect(p.aheadM, -100000);
      expect(p.milestone, 25);
      expect(p.message, contains('quarter'));
    });
    test('halfway, done and too late each have their words', () {
      JourneyProgress at(double km, DateTime today) =>
          JourneyProgress(journey: journey(), riddenM: km * 1000, today: today);
      expect(at(260, DateTime(2026, 12, 22)).message, contains('Halfway'));
      final done = at(500, DateTime(2026, 12, 23));
      expect(done.done, isTrue);
      expect(done.dailyNeededM, 0);
      expect(done.message, contains('made it to Chennai'));
      final late = at(100, DateTime(2026, 12, 27));
      expect(late.daysLeft, 0);
      expect(late.dailyNeededM, isNull);
      expect(late.message, contains('new finish date'));
      expect(
        at(0, DateTime(2026, 12, 18)).message,
        startsWith('Starts in 2 days'),
      );
    });
  });

  group('most ridden', () {
    test('popularity is the share of the route in popular cells', () {
      const cell = 0.01;
      // Cells along the first half only.
      final cells = [
        for (var i = 0; i < 50; i++)
          PopularCell(
            center: GeoPoint(
              ((11.0 + i * 0.01) / cell).floor() * cell + cell / 2,
              ((77.0) / cell).floor() * cell + cell / 2,
            ),
            riders: 4,
          ),
      ];
      final straight = [const GeoPoint(11.0, 77.0), const GeoPoint(12.0, 77.0)];
      expect(popularityOf(straight, cells, cell), closeTo(0.5, 0.03));
      expect(popularityOf(straight, const [], cell), 0);
    });
    test('the most ridden way wins; on a tie the shorter one', () {
      const a = PlannedRoute(points: [], distanceM: 500000, durationS: 0);
      const b = PlannedRoute(points: [], distanceM: 520000, durationS: 0);
      expect(mostRidden([a, b.withPopularity(0.4)])!.distanceM, 520000);
      expect(
        mostRidden([a.withPopularity(0.31), b.withPopularity(0.3)])!.distanceM,
        500000,
      );
      expect(mostRidden(const []), isNull);
    });
  });

  test('a journey row from the server', () {
    final j = JourneyRepository.fromRow({
      'id': 'j1',
      'user_id': 'u1',
      'group_id': 'g1',
      'name': 'CBE to MAA',
      'from_label': 'Coimbatore, Tamil Nadu, India',
      'from_lat': 11.0168,
      'from_lng': 76.9558,
      'to_label': 'Chennai',
      'to_lat': 13.0827,
      'to_lng': 80.2707,
      'route_coords': [
        [76.9558, 11.0168],
        [80.2707, 13.0827],
      ],
      'distance_m': 506000,
      'starts_on': '2026-12-20',
      'finish_by': '2026-12-24',
      'cycling_groups': {'name': 'Sunday Long Ride'},
    });
    expect(j.route.first.lat, 11.0168, reason: 'coordinates are lng, lat');
    expect(j.from.shortLabel, 'Coimbatore');
    expect(j.groupName, 'Sunday Long Ride');
    expect(j.finishBy, DateTime(2026, 12, 24));
  });

  test('planner errors read as plain words', () {
    expect(
      const RoutePlanException('rate_limited').message,
      contains('minute'),
    );
    expect(
      const RoutePlanException('anything').message,
      contains('connection'),
    );
  });
}
