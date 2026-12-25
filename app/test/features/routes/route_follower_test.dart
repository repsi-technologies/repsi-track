import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/features/routes/domain/route_follower.dart';

import '../tracking/track_helpers.dart';

/// Metres north and east of a fixed place.
GeoPoint at(double northM, [double eastM = 0]) => GeoPoint(
  12.97 + northM / metresPerDegLat,
  77.59 + eastM / (metresPerDegLat * 0.97448),
);

FollowedRoute route(List<GeoPoint> pts, double m) => FollowedRoute(
  name: 'Test',
  destination: 'Hosur',
  points: pts,
  distanceM: m,
);

void main() {
  final t0 = DateTime.utc(2026, 12, 25, 6);
  DateTime t(int s) => t0.add(Duration(seconds: s));

  // 10 km straight north, a point every 100 m.
  final straight = route([for (var i = 0; i <= 100; i++) at(i * 100)], 10000);

  test('on the way to the route, on it, and at the end', () {
    final f = RouteFollower(straight);
    var s = f.update(at(0, 800), t(0));
    expect(s.status, FollowStatus.approaching);
    expect(s.awayM, closeTo(800, 5));
    expect(s.remainingM, 10000);

    s = f.update(at(2000, 20), t(10));
    expect(s.status, FollowStatus.onRoute);
    expect(s.remainingM, closeTo(8000, 10));

    s = f.update(at(9980), t(20));
    expect(s.status, FollowStatus.arrived);
    // Riding on past the end doesn't call the rider off route.
    expect(f.update(at(12000), t(90)).status, FollowStatus.arrived);
  });

  test('a wrong turn is called after 15 s, one bad fix is not', () {
    final f = RouteFollower(straight)..update(at(1000), t(0));
    expect(f.update(at(1050, 300), t(2)).status, FollowStatus.onRoute);
    expect(f.update(at(1060), t(4)).status, FollowStatus.onRoute);
    expect(f.update(at(1060, 200), t(6)).status, FollowStatus.onRoute);
    expect(f.update(at(1060, 250), t(20)).status, FollowStatus.onRoute);
    final off = f.update(at(1060, 300), t(21));
    expect(off.status, FollowStatus.offRoute);
    expect(off.awayM, closeTo(300, 3));
    expect(off.remainingM, closeTo(8940, 15), reason: 'from where they left');
    expect(f.update(at(1500), t(60)).status, FollowStatus.onRoute);
  });

  test('a shortcut further along the route picks it up there', () {
    final f = RouteFollower(straight)..update(at(1000), t(0));
    final s = f.update(at(7000), t(900));
    expect(s.status, FollowStatus.onRoute);
    expect(s.remainingM, closeTo(3000, 10));
  });

  test('out and back on the same road: the way out comes first', () {
    final there = [for (var i = 0; i <= 50; i++) at(i * 100)];
    final f = RouteFollower(
      route([...there, ...there.reversed.skip(1)], 10000),
    );
    var s = f.state;
    for (var m = 0; m <= 5000; m += 50) {
      s = f.update(at(m.toDouble()), t(m ~/ 5));
      expect(s.remainingM, closeTo(10000 - m, 60), reason: 'out at $m m');
    }
    for (var m = 4950; m >= 100; m -= 50) {
      s = f.update(at(m.toDouble()), t(1000 + (5000 - m) ~/ 5));
      expect(s.remainingM, closeTo(m, 60), reason: 'back at $m m');
    }
  });

  test('turning round before the far end also counts as the way back', () {
    final there = [for (var i = 0; i <= 50; i++) at(i * 100)];
    final f = RouteFollower(
      route([...there, ...there.reversed.skip(1)], 10000),
    );
    for (var m = 0; m <= 4700; m += 20) {
      f.update(at(m.toDouble()), t(m ~/ 5));
    }
    var s = f.state;
    for (var m = 4680; m >= 2000; m -= 20) {
      s = f.update(at(m.toDouble()), t(2000 + (4700 - m) ~/ 5));
    }
    expect(s.remainingM, closeTo(2000, 60));
  });

  test('going back for a dropped bottle, then on', () {
    final f = RouteFollower(straight);
    for (final m in [0, 1000, 2000, 1900, 1700, 1500, 1200, 1000]) {
      f.update(at(m.toDouble()), t(m));
    }
    expect(f.state.remainingM, closeTo(9000, 60));
    expect(f.update(at(1100), t(3000)).remainingM, closeTo(8900, 60));
  });

  test('a loop starts at its start, not at its end', () {
    final loop = [at(0), at(2000), at(2000, 2000), at(0, 2000), at(0)];
    final f = RouteFollower(route(loop, 8000));
    final s = f.update(at(0), t(0));
    expect(s.status, FollowStatus.onRoute);
    expect(s.remainingM, closeTo(8000, 20));
  });

  test('a rough line gets more room than a fine one', () {
    expect(RouteFollower(straight).toleranceM, 60);
    final rough = RouteFollower(route([at(0), at(10000)], 10000));
    expect(rough.toleranceM, 1500);
    expect(rough.update(at(3000, 900), t(0)).status, FollowStatus.onRoute);
  });

  test('distance to go is by road, not along the drawn line', () {
    final f = RouteFollower(route(straight.points, 12000));
    expect(f.update(at(5000), t(0)).remainingM, closeTo(6000, 10));
  });

  test('survives being stored', () {
    final r = FollowedRoute.fromJson(
      jsonDecode(jsonEncode(straight.toJson())) as Map<String, dynamic>,
    );
    expect(r.destination, 'Hosur');
    expect(r.distanceM, 10000);
    expect(r.points, straight.points);
  });

  test('a long route is quick to search', () {
    final f = RouteFollower(
      route([for (var i = 0; i < 20000; i++) at(i * 30)], 600000),
    );
    final w = Stopwatch()..start();
    for (var i = 0; i < 100; i++) {
      f.update(at(i * 10), t(i * 2));
    }
    // One fix every 2 s: far below that, even on a slow phone.
    expect(w.elapsedMilliseconds / 100, lessThan(50));
  });
}
