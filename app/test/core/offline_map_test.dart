import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:repsi_track/core/map/offline_map_store_io.dart';
import 'package:repsi_track/core/map/offline_tiles.dart';
import 'package:repsi_track/core/models/geo_point.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const bengaluru = GeoPoint(12.9716, 77.5946);
  const hosur = GeoPoint(12.7409, 77.8253);
  const chennai = GeoPoint(13.0827, 80.2707);
  const kashmir = GeoPoint(34.0837, 74.7973);
  const kanyakumari = GeoPoint(8.0883, 77.5385);

  test('tile numbers match the OpenStreetMap scheme', () {
    // From the reference formula on the OSM wiki.
    expect(tileAt(bengaluru, 10), (z: 10, x: 732, y: 474));
    expect(tileAt(const GeoPoint(0, 0), 1), (z: 1, x: 1, y: 1));
  });

  test('a day ride gets streets; the whole of India less detail', () {
    final day = tilesAlong(const [bengaluru, hosur]);
    expect(day, hasLength(deepestZoom + 1));
    expect(day.first, [(z: 0, x: 0, y: 0)]);
    // No gaps between the two far-apart points.
    final xs = {for (final t in day.last) t.x};
    final lo = tileAt(bengaluru, 14).x, hi = tileAt(hosur, 14).x;
    for (var x = lo; x <= hi; x++) {
      expect(xs, contains(x));
    }
    for (final line in [
      const [bengaluru, chennai],
      const [kashmir, kanyakumari],
    ]) {
      final all = tilesAlong(line);
      expect(
        all.fold(0, (n, l) => n + l.length),
        lessThanOrEqualTo(maxOfflineTiles),
      );
      expect(all.length, greaterThan(11));
    }
  });

  group('saving', () {
    late Directory dir;
    late List<http.Request> asked;
    var running = 0, most = 0;
    var tileBytes = 100;
    int? failAfter;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('repsi maps');
      asked = [];
      running = most = 0;
      tileBytes = 100;
      failAfter = null;
    });
    tearDown(() => dir.delete(recursive: true));

    FileOfflineMapStore store() => FileOfflineMapStore(
      supported: true,
      root: () async => Directory('${dir.path}/maps'),
      client: MockClient((r) async {
        asked.add(r);
        most = ++running > most ? running : most;
        await Future<void>.delayed(Duration.zero);
        running--;
        if (r.url.path == '/planet') {
          return http.Response(
            jsonEncode({
              'tiles': [
                'https://tiles.openfreemap.org/planet/v1/{z}/{x}/{y}.pbf',
              ],
            }),
            200,
          );
        }
        if (r.url.path.contains('/planet/v1/')) {
          if (failAfter != null && failAfter! <= 0) {
            return http.Response('', 503);
          }
          if (failAfter != null) failAfter = failAfter! - 1;
        }
        return http.Response.bytes(List.filled(tileBytes, 7), 200);
      }),
    );

    test('polite, complete, and drawn from the phone near the route', () async {
      final s = store();
      final steps = await s.save('j1', const [bengaluru, hosur]).toList();
      expect(steps.last, 1);
      expect(most, lessThanOrEqualTo(4));
      expect(
        asked.every((r) => r.headers['User-Agent']!.startsWith('RepsiTrack/')),
        isTrue,
      );
      expect((await s.find('j1'))!.maxZoom, 14);

      final style =
          jsonDecode((await s.styleFor(bengaluru))!) as Map<String, dynamic>;
      expect(style['layers'], isNotEmpty);
      final source =
          (style['sources'] as Map<String, dynamic>)['osm']
              as Map<String, dynamic>;
      expect(source['maxzoom'], 14);
      final tiles = (source['tiles'] as List<dynamic>).single as String;
      expect(tiles, startsWith('file:///'));
      expect(tiles, isNot(contains(' ')), reason: 'iPhone folders have spaces');
      // The address leads to a file that is really there.
      final t = tileAt(bengaluru, 14);
      final file = tiles
          .replaceAll('{z}', '14')
          .replaceAll('{x}', '${t.x}')
          .replaceAll('{y}', '${t.y}');
      expect(File.fromUri(Uri.parse(file)).existsSync(), isTrue);
      final glyphs = (style['glyphs'] as String)
          .replaceAll('{fontstack}', 'Noto%20Sans%20Bold')
          .replaceAll('{range}', '1024-1279');
      expect(File.fromUri(Uri.parse(glyphs)).existsSync(), isTrue);

      expect(await s.styleFor(chennai), isNull);
      await s.delete('j1');
      expect(await s.find('j1'), isNull);
      expect(await s.styleFor(bengaluru), isNull);
    });

    test('cut off: not offered as saved, and goes on from there', () async {
      failAfter = 40;
      await expectLater(
        store().save('j1', const [bengaluru, hosur]).drain<void>(),
        throwsA(isA<HttpException>()),
      );
      expect(await store().find('j1'), isNull);
      failAfter = null;
      final before = asked.length;
      await store().save('j1', const [bengaluru, hosur]).drain<void>();
      final tiles = tilesAlong(const [bengaluru, hosur])
          .fold(0, (n, l) => n + l.length);
      expect(asked.length - before, 1 + tiles - 40);
      expect(await store().find('j1'), isNotNull);
    });

    test('stops at 50 MB with the zooms that fit', () async {
      tileBytes = 1024 * 1024;
      final s = store();
      await s.save('j1', const [bengaluru, hosur]).drain<void>();
      final map = (await s.find('j1'))!;
      expect(map.bytes, lessThanOrEqualTo(maxOfflineBytes));
      expect(map.maxZoom, inInclusiveRange(8, 13));
      expect(
        Directory('${dir.path}/maps/j1/${map.maxZoom + 1}').existsSync(),
        isFalse,
      );
      expect(await s.styleFor(bengaluru), contains('"maxzoom":${map.maxZoom}'));
    });
  });
}
