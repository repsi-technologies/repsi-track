import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/core/utils/geo.dart';
import 'package:repsi_track/features/tracking/domain/route_builder.dart';
import 'package:repsi_track/features/tracking/domain/track_point.dart';

const _perDeg = 111195.0;
final _t0 = DateTime.utc(2026, 12, 18, 1);

/// Metres east and north of a place in Bengaluru.
TrackPoint _at(double s, double east, double north, {double acc = 5}) =>
    TrackPoint(
      lat: 12.97 + north / _perDeg,
      lng: 77.59 + east / (_perDeg * math.cos(12.97 * math.pi / 180)),
      timeUtc: _t0.add(Duration(milliseconds: (s * 1000).round())),
      accuracyM: acc,
    );

(double, double) _xy(GeoPoint p) => (
  (p.lng - 77.59) * _perDeg * math.cos(12.97 * math.pi / 180),
  (p.lat - 12.97) * _perDeg,
);

double _toLine((double, double) p, List<(double, double)> line) {
  var best = double.infinity;
  for (var i = 1; i < line.length; i++) {
    final a = line[i - 1], b = line[i];
    final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
    final l2 = dx * dx + dy * dy;
    final t = l2 == 0
        ? 0.0
        : (((p.$1 - a.$1) * dx + (p.$2 - a.$2) * dy) / l2).clamp(0.0, 1.0);
    final ex = p.$1 - a.$1 - t * dx, ey = p.$2 - a.$2 - t * dy;
    best = math.min(best, math.sqrt(ex * ex + ey * ey));
  }
  return best;
}

/// The road: 400 m north, a right-angle corner, 300 m east, a bend south.
final _road = [
  (0.0, 0.0),
  (0.0, 400.0),
  (300.0, 400.0),
  for (var a = 0; a <= 90; a += 5)
    (
      300 + 60 * math.sin(a * math.pi / 180),
      340 + 60 * math.cos(a * math.pi / 180),
    ),
  (360.0, 100.0),
];

/// Riding it at 6 m/s with a fix every 2 s and [sigma] metres of GPS noise.
List<TrackPoint> _ride(double sigma, {required double acc, int seed = 7}) {
  final rnd = math.Random(seed);
  double gauss() =>
      math.sqrt(-2 * math.log(1 - rnd.nextDouble())) *
      math.cos(2 * math.pi * rnd.nextDouble());
  final out = <TrackPoint>[];
  var s = 0.0, along = 0.0;
  for (var i = 1; i < _road.length; i++) {
    final a = _road[i - 1], b = _road[i];
    final len = math.sqrt(math.pow(b.$1 - a.$1, 2) + math.pow(b.$2 - a.$2, 2));
    while (along <= len) {
      final t = along / len;
      out.add(
        _at(
          s,
          a.$1 + (b.$1 - a.$1) * t + sigma * gauss(),
          a.$2 + (b.$2 - a.$2) * t + sigma * gauss(),
          acc: acc,
        ),
      );
      s += 2;
      along += 12;
    }
    along -= len;
  }
  return out;
}

void main() {
  test('a noisy ride is drawn closer to the road than it was recorded', () {
    for (final (sigma, acc) in [(3.0, 5.0), (7.0, 12.0)]) {
      final track = _ride(sigma, acc: acc);
      final line = buildRouteLine(track);
      expect(line.parts, hasLength(1));
      double mean(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;
      final raw = mean([
        for (final p in track) _toLine(_xy(GeoPoint(p.lat, p.lng)), _road),
      ]);
      final drawn = [for (final p in line.points) _toLine(_xy(p), _road)];
      expect(mean(drawn), lessThan(raw * 0.85), reason: 'noise $sigma m');
    }
  });

  test('corners stay corners', () {
    final line = buildRouteLine(_ride(0, acc: 4));
    final drawn = [for (final p in line.points) _xy(p)];
    // The recorded fixes on either side of the corner cut it by 3.6 m.
    expect(_toLine((0, 400), drawn), lessThan(5.5));
  });

  test('one wild fix does not bend the line', () {
    final line = buildRouteLine([
      for (var i = 0; i < 20; i++) _at(i * 2, i == 10 ? 70 : 0, i * 12),
    ]);
    for (final p in line.points) {
      expect(_xy(p).$1.abs(), lessThan(1));
    }
  });

  test('waiting at a light leaves no scribble', () {
    final rnd = math.Random(3);
    final line = buildRouteLine([
      for (var i = 0; i < 10; i++) _at(i * 2, 0, i * 12),
      for (var i = 0; i < 40; i++)
        _at(20 + i * 2, rnd.nextDouble() * 3 - 1.5, 110 + rnd.nextDouble() * 3),
      for (var i = 0; i < 10; i++) _at(100 + i * 2, 0, 122 + i * 12),
    ]);
    expect(line.points.length, lessThan(12));
  });

  test('lost signal and moving while paused break the line', () {
    final lost = buildRouteLine([
      _at(0, 0, 0),
      _at(2, 0, 12),
      _at(60, 0, 400),
      _at(62, 0, 412),
    ]);
    expect(lost.parts, hasLength(2));
    expect(_xy(lost.jumps.single.$1).$2, closeTo(12, 0.5));
    expect(_xy(lost.jumps.single.$2).$2, closeTo(400, 0.5));

    final pause = PauseSpan(
      _t0.add(const Duration(seconds: 3)),
      _t0.add(const Duration(seconds: 9)),
    );
    final moved = [_at(0, 0, 0), _at(2, 0, 12), _at(10, 0, 80), _at(12, 0, 92)];
    expect(buildRouteLine(moved, pauses: [pause]).parts, hasLength(2));
    expect(buildRouteLine(moved).parts, hasLength(1));
  });

  test('a long ride keeps its shape and is quick to prepare', () {
    final track = [
      for (var i = 0; i < 12000; i++)
        _at(i * 2, 300 * math.sin(i / 40), i * 10.0),
    ];
    final watch = Stopwatch()..start();
    final line = buildRouteLine(track);
    watch.stop();
    final drawn = [for (final p in line.points) _xy(p)];
    for (var i = 100; i < 12000; i += 997) {
      expect(_toLine((300 * math.sin(i / 40), i * 10.0), drawn), lessThan(2.5));
    }
    expect(watch.elapsedMilliseconds, lessThan(1500));
    printOnFailure('${watch.elapsedMilliseconds} ms');
  });

  test('empty and single-point tracks', () {
    expect(buildRouteLine(const []).isEmpty, isTrue);
    expect(buildRouteLine([_at(0, 0, 0)]).points, hasLength(1));
  });

  // The public page draws with web/live/route.js. Both must give this line.
  test('matches the shared example', () {
    final file = File('test/fixtures/route_line.json');
    final track = [
      ..._ride(4, acc: 8),
      for (final p in _ride(4, acc: 8, seed: 9))
        TrackPoint(
          lat: p.lat + 0.02,
          lng: p.lng,
          timeUtc: p.timeUtc.add(const Duration(minutes: 20)),
          accuracyM: p.accuracyM,
        ),
    ];
    final line = buildRouteLine(track);
    if (Platform.environment['UPDATE_FIXTURE'] == '1') {
      file.writeAsStringSync(
        jsonEncode({
          'points': [
            for (final p in track)
              [p.lat, p.lng, p.timeUtc.millisecondsSinceEpoch, p.accuracyM],
          ],
          'line': [
            for (final part in line.parts)
              [
                for (final p in part) [p.lng, p.lat],
              ],
          ],
        }),
      );
    }
    final want = (jsonDecode(file.readAsStringSync()) as Map)['line'] as List;
    expect(line.parts, hasLength(want.length));
    for (var i = 0; i < want.length; i++) {
      final part = want[i] as List;
      expect(line.parts[i], hasLength(part.length));
      for (var j = 0; j < part.length; j++) {
        final [lng as num, lat as num] = part[j] as List;
        final p = line.parts[i][j];
        expect(
          haversineM(p.lat, p.lng, lat.toDouble(), lng.toDouble()),
          lessThan(0.05),
        );
      }
    }
  });
}
