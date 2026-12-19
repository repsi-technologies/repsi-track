import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/features/evidence/data/evidence_store.dart';
import 'package:repsi_track/features/evidence/domain/evidence_files.dart';
import 'package:repsi_track/features/evidence/domain/log_entry.dart';
import 'package:repsi_track/features/evidence/domain/ride_evidence.dart';
import 'package:repsi_track/features/tracking/domain/route_builder.dart';
import 'package:repsi_track/features/tracking/domain/track_point.dart';

final t0 = DateTime.utc(2026, 12, 19, 17); // 22:30 in India

TrackPoint at(int s, double northM, {double? alt = 300}) => TrackPoint(
  lat: 12.97 + northM / 111195,
  lng: 77.59,
  timeUtc: t0.add(Duration(seconds: s)),
  accuracyM: 5,
  altitudeM: alt,
);

RideEvidence evidence(
  List<TrackPoint> points, {
  List<LogEntry> log = const [],
  String title = 'Kashmir to Kanyakumari',
}) => RideEvidence(
  rideId: 'r1',
  title: title,
  startedAt: t0,
  endedAt: points.last.timeUtc,
  finished: true,
  points: points,
  log: log,
);

void main() {
  test('days change at local midnight; stops and gaps are listed', () {
    final e = evidence([
      for (var s = 0; s <= 600; s += 10) at(s, s * 5), // 3 km
      // 20 minutes of standing, one point a minute.
      for (var m = 1; m <= 20; m++) at(600 + m * 60, 3000 + (m % 2) * 2),
      // Riding past 00:00 in India (18:30 UTC, 5400 s).
      for (var s = 1810; s <= 6000; s += 10) at(s, 3000 + (s - 1800) * 5),
      // 10 minutes without a signal.
      at(6600, 27000),
    ]);
    expect(e.days.map((d) => d.day.day), [19, 20]);
    expect(
      e.days.fold<double>(0, (a, d) => a + d.distanceM),
      closeTo(e.distanceM, 0.01),
    );
    expect(e.stops, hasLength(1));
    expect(e.stops.single.length.inMinutes, closeTo(20, 1));
    expect(e.gaps.single.length, const Duration(minutes: 10));
    expect(e.segmentStarts, hasLength(2));
    expect(e.elapsed, const Duration(seconds: 6600));
  });

  test('typed text is safe in XML and in a spreadsheet', () {
    final e = evidence(
      [at(0, 0), at(2, 10)],
      title: 'A & B <1>',
      log: [
        LogEntry(
          id: 'l1',
          kind: LogKind.witness,
          at: t0,
          distanceM: 10,
          lat: 12.97,
          lng: 77.59,
          place: 'Café "Star", Nagpur',
          note: '=1+1',
          witnessName: 'కుమార్',
          witnessContact: '+91 90000 00000',
        ),
      ],
    );
    final gpx = gpxFile(e).join();
    expect(gpx, contains('A &amp; B &lt;1&gt;'));
    expect(gpx, contains('<type>Witness</type>'));
    final csv = logBookFile(e).join();
    expect(csv, contains('"Café ""Star"", Nagpur"'));
    expect(csv, contains("'=1+1"));
    expect(csv, contains("'+91 90000 00000"));
    expect(csv, contains('కుమార్'));
    expect(csv, contains('UTC+05:30'));

    // Checked against an XML parser outside Dart when the folder is given.
    final out = Platform.environment['EVIDENCE_OUT'];
    if (out != null) {
      File('$out/t.gpx').writeAsStringSync(gpx);
      File('$out/t.kml').writeAsStringSync(kmlFile(e).join());
      File('$out/t.csv').writeAsStringSync(csv);
    }
  });

  test('KML keeps a time for every point', () {
    final kml = kmlFile(evidence([at(0, 0), at(2, 10), at(4, 20)])).join();
    final track = kml.substring(kml.indexOf('<gx:Track>'));
    expect('<when>'.allMatches(track), hasLength(3));
    expect('<gx:coord>'.allMatches(track), hasLength(3));
  });

  test('ten days and 300,000 points: log, files and map line', () async {
    final points = [
      for (var i = 0; i < 300000; i++) at(i * 3, i * 12, alt: 300 + i % 50),
    ];
    final e = evidence(points);
    expect(e.distanceM, closeTo(299999 * 12, 100));
    expect(e.days.length, inInclusiveRange(10, 12));

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final dir = Directory.systemTemp.createTempSync('evidence');
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final f in EvidenceFormat.values) {
      final file = await EvidenceStore(db).write(e, f, dir);
      expect(file.lengthSync(), greaterThan(500));
    }

    // The live map: once everything, then one more fix at a time.
    final line = GrowingRouteLine();
    final growing = points.sublist(0, 299000);
    line.build('r1', growing, const []);
    final clock = Stopwatch()..start();
    for (var i = 299000; i < 299050; i++) {
      growing.add(points[i]);
      line.build('r1', growing, const []);
    }
    final perFixMs = clock.elapsedMilliseconds / 50;
    expect(perFixMs, lessThan(100));
    final route = line.build('r1', growing, const []);
    expect(route.parts, hasLength(1), reason: 'pieces join without a break');
    expect(route.start!.lat, closeTo(points.first.lat, 1e-4));
    expect(route.end!.lat, closeTo(growing.last.lat, 1e-4));
  });

  test('a short ride is drawn exactly as before', () {
    final points = [for (var i = 0; i < 500; i++) at(i * 2, i * 10)];
    final a = GrowingRouteLine().build('r1', points, const []).points;
    final b = buildRouteLine(points).points;
    expect(
      a.map((p) => (p.lat, p.lng)).toList(),
      b.map((p) => (p.lat, p.lng)).toList(),
    );
  });
}
