import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/features/imports/application/ride_import.dart';
import 'package:repsi_track/features/imports/domain/gpx_decoder.dart';
import 'package:repsi_track/features/sync/application/sync_controller.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';

import 'fit_import_test.dart' show sampleRide;

final _t0 = DateTime.utc(2026, 12, 20, 1);

/// 60 points, 2 s and 11 m apart; [split] starts a second stretch 10 minutes
/// and 1 km later, as after a pause.
String gpx({
  String? type,
  bool times = true,
  bool split = false,
  bool zulu = true,
}) {
  final b = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<gpx version="1.1" creator="Samsung Health" '
    'xmlns="http://www.topografix.com/GPX/1/1"><trk>'
    '${type == null ? '' : '<type>$type</type>'}<trkseg>',
  );
  for (var i = 0; i < 60; i++) {
    final later = split && i >= 30;
    if (split && i == 30) b.write('</trkseg><trkseg>');
    var t = _t0
        .add(Duration(seconds: i * 2 + (later ? 600 : 0)))
        .toIso8601String();
    if (!zulu) t = t.replaceAll('Z', '');
    b.write(
      '<trkpt lat="${11.0168 + i * 0.0001 + (later ? 0.009 : 0)}" '
      'lon="76.9558"><ele>411.5</ele>${times ? '<time>$t</time>' : ''}'
      '</trkpt>',
    );
  }
  b.write('</trkseg></trk></gpx>');
  return b.toString();
}

Uint8List bytes(String s) => Uint8List.fromList(utf8.encode(s));

Uint8List zip(String name, List<int> content) => Uint8List.fromList(
  ZipEncoder().encode(Archive()..addFile(ArchiveFile.bytes(name, content))),
);

class _QuietSync extends SyncController {
  @override
  SyncStatus build() => const SyncStatus();
  @override
  Future<void> syncNow({bool force = false, bool live = false}) async {}
}

void main() {
  group('GPX reader', () {
    test('reads time, position and height', () {
      final g = decodeGpx(gpx());
      expect(g.segments, hasLength(1));
      expect(g.pointCount, 60);
      final p = g.segments.first.first;
      expect(p.timeUtc, _t0);
      expect(p.lat, closeTo(11.0168, 1e-9));
      expect(p.lng, 76.9558);
      expect(p.altitudeM, 411.5);
    });

    test('a time without a zone is UTC, not the phone\'s time', () {
      final p = decodeGpx(gpx(zulu: false)).segments.first.first;
      expect(p.timeUtc, _t0);
      expect(p.timeUtc.isUtc, isTrue);
    });

    test('knows other sports; a missing or odd type may be a ride', () {
      expect(decodeGpx(gpx()).isCycling, isTrue);
      expect(decodeGpx(gpx(type: 'cycling')).isCycling, isTrue);
      expect(decodeGpx(gpx(type: '11007')).isCycling, isTrue);
      expect(decodeGpx(gpx(type: 'Running')).isCycling, isFalse);
    });

    test('refuses what is not GPX', () {
      expect(() => decodeGpx('hello'), throwsA(isA<GpxFormatException>()));
      expect(() => decodeGpx('<kml/>'), throwsA(isA<GpxFormatException>()));
    });
  });

  group('import', () {
    late AppDatabase db;
    late ProviderContainer c;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      c = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          currentUserIdProvider.overrideWithValue('u1'),
          riderWeightProvider.overrideWithValue(70),
          syncControllerProvider.overrideWith(_QuietSync.new),
        ],
      );
    });
    tearDown(() async {
      c.dispose();
      await db.close();
    });

    Future<String> import(Uint8List b) =>
        c.read(rideImporterProvider).import(b);

    Future<Map<String, dynamic>> summary(String id) async {
      final r = await (db.select(
        db.localRides,
      )..where((r) => r.id.equals(id))).getSingle();
      expect(r.status, RideStatus.finished);
      return jsonDecode(r.summaryJson!) as Map<String, dynamic>;
    }

    Matcher refused(String words) => throwsA(
      isA<RideImportException>().having(
        (e) => e.message,
        'message',
        contains(words),
      ),
    );

    test('a Samsung Health GPX file becomes a finished ride', () async {
      final s = await summary(await import(bytes(gpx())));
      expect(s['distance_m'], closeTo(59 * 11.12, 3));
      expect(await db.select(db.localPoints).get(), hasLength(60));
    });

    test('a pause in the file is not ridden distance or time', () async {
      final s = await summary(await import(bytes(gpx(split: true))));
      expect(s['distance_m'], closeTo(58 * 11.12, 3));
      expect(s['elapsed_time_s'], closeTo(117, 2));
    });

    test('Garmin\'s "Export Original" zip works as it is', () async {
      final s = await summary(
        await import(zip('123_ACTIVITY.fit', sampleRide())),
      );
      expect(s['distance_m'], greaterThan(600));
      expect(() => import(zip('notes.txt', [1, 2, 3])), refused('FIT or GPX'));
      expect(
        () => import(Uint8List.fromList([0x50, 0x4B, 3, 4, 9, 9])),
        throwsA(isA<RideImportException>()),
      );
    });

    test('the same ride from another device is refused', () async {
      await import(bytes(gpx()));
      expect(
        () => import(sampleRide(start: _t0.add(const Duration(seconds: 90)))),
        refused('already'),
      );
    });

    test('refuses runs, planned routes and other files plainly', () async {
      expect(() => import(bytes(gpx(type: 'running'))), refused('bike ride'));
      expect(() => import(bytes(gpx(times: false))), refused('planned route'));
      expect(() => import(bytes('hello')), refused('FIT or GPX'));
      expect(await db.select(db.localRides).get(), isEmpty);
    });
  });
}
