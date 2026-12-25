import 'dart:math' as math;

import '../models/geo_point.dart';
import '../utils/geo.dart';

typedef MapTile = ({int z, int x, int y});

/// OpenFreeMap's limits for one saved area (ADR-034).
const maxOfflineTiles = 3000;
const maxOfflineBytes = 50 * 1024 * 1024;

/// The most detailed tiles there are; closer in, the map enlarges these.
const deepestZoom = 14;

MapTile tileAt(GeoPoint p, int z) {
  final n = 1 << z;
  final lat = p.lat.clamp(-85.05, 85.05) * math.pi / 180;
  int cap(double v) => v.floor().clamp(0, n - 1);
  return (
    z: z,
    x: cap((p.lng + 180) / 360 * n),
    y: cap((1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n),
  );
}

/// The tiles within about [aroundM] of [line], zoomed-out ones first. Stops
/// before the zoom that would go over [max] tiles.
List<List<MapTile>> tilesAlong(
  List<GeoPoint> line, {
  double aroundM = 1000,
  int max = maxOfflineTiles,
}) {
  // A point at least every 500 m, so no tile is skipped.
  final pts = <GeoPoint>[];
  for (var i = 0; i < line.length; i++) {
    if (i > 0) {
      final a = line[i - 1], b = line[i];
      final n = haversineM(a.lat, a.lng, b.lat, b.lng) ~/ 500;
      for (var k = 1; k <= n; k++) {
        final f = k / (n + 1);
        pts.add(
          GeoPoint(a.lat + (b.lat - a.lat) * f, a.lng + (b.lng - a.lng) * f),
        );
      }
    }
    pts.add(line[i]);
  }
  final out = <List<MapTile>>[];
  var total = 0;
  for (var z = 0; z <= deepestZoom; z++) {
    final tiles = <MapTile>{};
    for (final p in pts) {
      final dLat = aroundM / 110540;
      final dLng = aroundM / (111320 * math.cos(p.lat * math.pi / 180));
      final a = tileAt(GeoPoint(p.lat + dLat, p.lng - dLng), z);
      final b = tileAt(GeoPoint(p.lat - dLat, p.lng + dLng), z);
      for (var x = a.x; x <= b.x; x++) {
        for (var y = a.y; y <= b.y; y++) {
          tiles.add((z: z, x: x, y: y));
        }
      }
    }
    total += tiles.length;
    if (total > max) break;
    out.add(tiles.toList());
  }
  return out;
}
