import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/core/widgets/avatar.dart';
import 'package:repsi_track/core/widgets/map_view.dart';

void main() {
  group('tile source', () {
    test('without a key the map uses OpenStreetMap, not an empty grid', () {
      final s = MapTileSource.forKey('');
      expect(s.urlTemplate, 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
      expect(s.attribution, contains('OpenStreetMap'));
      expect(s.darken, isTrue);
    });

    test('with a key it uses CARTO dark and escapes the key', () {
      final s = MapTileSource.forKey('a b&c');
      expect(s.urlTemplate, startsWith('https://basemaps.cartocdn.com/'));
      expect(s.urlTemplate, endsWith('?key=a+b%26c'));
      expect(
        s.attribution,
        allOf(contains('OpenStreetMap'), contains('CARTO')),
      );
      expect(s.darken, isFalse);
    });

    test('apps name themselves to the map server, the website does not', () {
      expect(
        MapTileSource.headers(web: false)['User-Agent'],
        startsWith('RepsiTrack/'),
      );
      expect(MapTileSource.headers(web: true), isEmpty);
    });

    test('tiles are on by default', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(mapTilesEnabledProvider), isTrue);
    });
  });

  group('following the rider', () {
    const start = GeoPoint(12.9763, 77.5929);
    const later = GeoPoint(12.9963, 77.5929); // about 2.2 km north

    Future<void> pumpMap(WidgetTester tester, GeoPoint me) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [mapTilesEnabledProvider.overrideWithValue(false)],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: RepsiMap(center: start, me: me, follow: true),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    double offCentre(WidgetTester tester) =>
        (tester.getCenter(find.byKey(RepsiMap.meKey)) -
                tester.getCenter(find.byType(FlutterMap)))
            .distance;

    testWidgets('keeps the rider in the middle as they move', (tester) async {
      await pumpMap(tester, start);
      expect(offCentre(tester), lessThan(2));
      await pumpMap(tester, later);
      expect(offCentre(tester), lessThan(2));
      expect(find.byTooltip('Centre on me'), findsNothing);
    });

    testWidgets('dragging stops following until Centre on me is tapped', (
      tester,
    ) async {
      await pumpMap(tester, start);
      await tester.drag(find.byType(FlutterMap), const Offset(0, 160));
      await tester.pumpAndSettle();
      await pumpMap(tester, const GeoPoint(12.9764, 77.5929));
      expect(offCentre(tester), greaterThan(50));

      await tester.tap(find.byTooltip('Centre on me'));
      await tester.pumpAndSettle();
      expect(offCentre(tester), lessThan(2));
      expect(find.byTooltip('Centre on me'), findsNothing);
    });
  });

  group('keeping a group in view', () {
    const me = GeoPoint(12.97, 77.59);

    MapRider rider(String id, double lat, {bool online = true}) => MapRider(
      id: id,
      name: id,
      position: GeoPoint(lat, 77.59),
      online: online,
    );

    Future<void> pumpMap(WidgetTester tester, List<MapRider> riders) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [mapTilesEnabledProvider.overrideWithValue(false)],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: RepsiMap(
              center: me,
              me: me,
              riders: riders,
              fitRiders: true,
              riderPadding: const EdgeInsets.fromLTRB(40, 80, 40, 260),
              onRiderTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    /// Inside the part of the map that nothing covers.
    bool inView(WidgetTester tester, Finder f) {
      final at = tester.getCenter(f),
          map = tester.getRect(find.byType(FlutterMap));
      return at.dy >= map.top + 78 && at.dy <= map.bottom - 258;
    }

    Finder avatar(String id) =>
        find.byWidgetPredicate((w) => w is RiderAvatar && w.name == id);

    testWidgets('a rider who moves off stays on the screen', (tester) async {
      await pumpMap(tester, [rider('Ben', 12.972)]);
      expect(inView(tester, avatar('Ben')), isTrue);
      expect(inView(tester, find.byKey(RepsiMap.meKey)), isTrue);

      await pumpMap(tester, [rider('Ben', 13.05)]); // 9 km north
      expect(inView(tester, avatar('Ben')), isTrue);
      expect(inView(tester, find.byKey(RepsiMap.meKey)), isTrue);
    });

    testWidgets('someone without signal far away does not shrink the map', (
      tester,
    ) async {
      await pumpMap(tester, [rider('Ben', 12.972)]);
      final gap = tester.getCenter(avatar('Ben'));
      await pumpMap(tester, [
        rider('Ben', 12.972),
        rider('Far', 14, online: false),
      ]);
      expect(tester.getCenter(avatar('Ben')), gap);
    });

    testWidgets('everyone in one place works too', (tester) async {
      await pumpMap(tester, [rider('Ben', 12.97)]);
      expect(tester.takeException(), isNull);
      expect(inView(tester, avatar('Ben')), isTrue);
    });

    testWidgets('looking around stops it until Show everyone is tapped', (
      tester,
    ) async {
      await pumpMap(tester, [rider('Ben', 12.972)]);
      expect(find.byTooltip('Show everyone'), findsNothing);
      await tester.drag(find.byType(FlutterMap), const Offset(0, 300));
      await tester.pumpAndSettle();
      await pumpMap(tester, [rider('Ben', 12.9721)]);
      expect(inView(tester, find.byKey(RepsiMap.meKey)), isFalse);

      await tester.tap(find.byTooltip('Show everyone'));
      await tester.pumpAndSettle();
      expect(inView(tester, find.byKey(RepsiMap.meKey)), isTrue);
      expect(inView(tester, avatar('Ben')), isTrue);
    });
  });
}
