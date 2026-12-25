import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/geo_point.dart';
import '../widgets/map_view.dart';
import 'offline_map_store.dart';
import 'offline_tiles.dart';

OfflineMapStore createOfflineMapStore() => FileOfflineMapStore(
  // The other systems draw the map from pictures.
  supported: Platform.isAndroid || Platform.isIOS,
  root: () async =>
      Directory('${(await getApplicationSupportDirectory()).path}/maps'),
  client: http.Client(),
);

/// Tiles and letter shapes as plain files, which the map engine reads through
/// `file://` addresses: `<id>/<z>/<x>/<y>.pbf` and `fonts/<name>/<range>.pbf`.
class FileOfflineMapStore implements OfflineMapStore {
  FileOfflineMapStore({
    required this.supported,
    required this.root,
    required this.client,
  });

  @override
  final bool supported;
  final Future<Directory> Function() root;
  final http.Client client;

  static const _tileJson = 'https://tiles.openfreemap.org/planet';
  static const _fonts = 'https://tiles.openfreemap.org/fonts';
  static const fontNames = [
    'Noto Sans Regular',
    'Noto Sans Bold',
    'Noto Sans Italic',
  ];

  /// Latin, and the scripts of India for places without a Latin name.
  static const _fontRanges = [
    0, 256, 512, 7680, 8192, //
    2304, 2560, 2816, 3072, 3328,
  ];

  /// OpenFreeMap allows 4 at a time.
  static const _parallel = 4;
  static const _timeout = Duration(seconds: 30);

  static String _name(String id) =>
      id.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');

  Future<Directory> _dir(String id) async =>
      Directory('${(await root()).path}/${_name(id)}');

  File _tileFile(Directory dir, MapTile t) =>
      File('${dir.path}/${t.z}/${t.x}/${t.y}.pbf');

  @override
  Future<OfflineMap?> find(String id) async => _read(await _dir(id));

  Future<OfflineMap?> _read(Directory dir) async {
    try {
      final m = jsonDecode(
        await File('${dir.path}/map.json').readAsString(),
      ) as Map<String, dynamic>;
      return OfflineMap(
        id: m['id'] as String,
        maxZoom: m['max_zoom'] as int,
        bytes: m['bytes'] as int,
      );
    } catch (_) {
      return null; // not there, or not finished
    }
  }

  @override
  Stream<double> save(String id, List<GeoPoint> route) async* {
    if (!supported) throw UnsupportedError('No offline maps here');
    final levels = tilesAlong(route);
    final dir = await _dir(id);
    final info = jsonDecode(
      utf8.decode((await _get(Uri.parse(_tileJson)))!),
    ) as Map<String, dynamic>;
    final template = (info['tiles'] as List<dynamic>).first as String;
    await _saveFonts();

    final total = levels.fold(0, (n, l) => n + l.length);
    var done = 0, bytes = 0, maxZoom = -1;
    for (final level in levels) {
      var levelBytes = 0;
      for (var i = 0; i < level.length; i += _parallel) {
        final sizes = await Future.wait([
          for (final t in level.sublist(
            i,
            math.min(i + _parallel, level.length),
          ))
            _saveTile(template, dir, t),
        ]);
        levelBytes += sizes.fold(0, (a, b) => a + b);
        done += sizes.length;
        yield done / total;
        if (bytes + levelBytes > maxOfflineBytes) break;
      }
      // Over the limit: the map ends at the zoom before this one.
      if (bytes + levelBytes > maxOfflineBytes) {
        final half = Directory('${dir.path}/${level.first.z}');
        if (await half.exists()) await half.delete(recursive: true);
        break;
      }
      bytes += levelBytes;
      maxZoom = level.first.z;
    }
    if (maxZoom < 0) throw StateError('no tiles');
    await File('${dir.path}/map.json').writeAsString(
      jsonEncode({'id': id, 'max_zoom': maxZoom, 'bytes': bytes}),
    );
    yield 1;
  }

  /// Bytes of the tile, from the phone when it is there already.
  Future<int> _saveTile(String template, Directory dir, MapTile t) async {
    final file = _tileFile(dir, t);
    if (await file.exists()) return file.length();
    final data = await _get(
      Uri.parse(
        template
            .replaceAll('{z}', '${t.z}')
            .replaceAll('{x}', '${t.x}')
            .replaceAll('{y}', '${t.y}'),
      ),
    );
    await _write(file, data ?? Uint8List(0));
    return data?.length ?? 0;
  }

  /// The engine holds a tile back until every letter range it names has
  /// loaded, so ranges without letters are there as empty files.
  Future<void> _saveFonts() async {
    final fonts = Directory('${(await root()).path}/fonts');
    final ready = File('${fonts.path}/ready');
    if (await ready.exists()) return;
    for (final name in fontNames) {
      for (var from = 0; from < 65536; from += 256) {
        final range = '$from-${from + 255}';
        final data = _fontRanges.contains(from)
            ? await _get(
                Uri.parse('$_fonts/${Uri.encodeComponent(name)}/$range.pbf'),
              )
            : null;
        await _write(
          File('${fonts.path}/$name/$range.pbf'),
          data ?? Uint8List(0),
        );
      }
    }
    await ready.writeAsString('');
  }

  /// Written under another name first: a half-written file never counts.
  Future<void> _write(File file, Uint8List data) async {
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    await part.writeAsBytes(data);
    await part.rename(file.path);
  }

  /// Null when the server has nothing there (open sea).
  Future<Uint8List?> _get(Uri uri) async {
    final r = await client
        .get(uri, headers: const {'User-Agent': MapTileSource.userAgent})
        .timeout(_timeout);
    if (r.statusCode == 404 || r.statusCode == 204) return null;
    if (r.statusCode != 200) {
      throw HttpException('map server said ${r.statusCode}', uri: uri);
    }
    return r.bodyBytes;
  }

  @override
  Future<void> delete(String id) async {
    final dir = await _dir(id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  @override
  Future<String?> styleFor(GeoPoint at) async {
    final base = await root();
    if (!supported || !await base.exists()) return null;
    await for (final dir in base.list()) {
      if (dir is! Directory) continue;
      final map = await _read(dir);
      if (map == null) continue;
      if (!await _tileFile(dir, tileAt(at, map.maxZoom)).exists()) continue;
      final style = jsonDecode(
        await rootBundle.loadString(
          RepsiMapStyle.asset.substring('asset://'.length),
        ),
      ) as Map<String, dynamic>;
      return jsonEncode({
        ...style,
        'glyphs': '${Uri.file(base.path)}/fonts/{fontstack}/{range}.pbf',
        'sources': {
          'osm': {
            'type': 'vector',
            'tiles': ['${Uri.file(dir.path)}/{z}/{x}/{y}.pbf'],
            'minzoom': 0,
            'maxzoom': map.maxZoom,
          },
        },
      });
    }
    return null;
  }
}
