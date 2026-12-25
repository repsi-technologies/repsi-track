import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/features/imports/application/ride_import.dart';
import 'package:repsi_track/features/imports/domain/fit_decoder.dart';
import 'package:repsi_track/features/sync/application/sync_controller.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';

/// Builds a small FIT activity file by hand, as the public FIT protocol
/// describes it, so the reader is tested without a binary fixture.
class FitWriter {
  final _b = BytesBuilder();
  static final epoch = DateTime.utc(1989, 12, 31);

  void _u8(int v) => _b.addByte(v & 0xFF);
  void _u16(int v) => _b.add(
    (ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List(),
  );
  void _u32(int v) => _b.add(
    (ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List(),
  );
  void _i32(int v) =>
      _b.add((ByteData(4)..setInt32(0, v, Endian.little)).buffer.asUint8List());

  static int semi(double deg) => (deg * 2147483648 / 180).round();
  static int fitTime(DateTime t) => t.difference(epoch).inSeconds;

  /// record: timestamp, lat, lng, altitude, speed.
  void defineRecord() {
    _u8(0x40); // definition, local 0
    _u8(0);
    _u8(0); // little endian
    _u16(20);
    _u8(5);
    for (final f in [
      [253, 4, 0x86],
      [0, 4, 0x85],
      [1, 4, 0x85],
      [2, 2, 0x84],
      [6, 2, 0x84],
    ]) {
      f.forEach(_u8);
    }
  }

  void record(DateTime t, double lat, double lng, {double alt = 400}) {
    _u8(0x00);
    _u32(fitTime(t));
    _i32(semi(lat));
    _i32(semi(lng));
    _u16(((alt + 500) * 5).round());
    _u16(6000); // 6 m/s
  }

  /// A record without a position (indoor second): 0x7FFFFFFF is "invalid".
  void recordNoFix(DateTime t) {
    _u8(0x00);
    _u32(fitTime(t));
    _i32(0x7FFFFFFF);
    _i32(0x7FFFFFFF);
    _u16(0xFFFF);
    _u16(0xFFFF);
  }

  /// A compressed-timestamp record (local 1): lat, lng only.
  void defineCompressed() {
    _u8(0x41);
    _u8(0);
    _u8(0);
    _u16(20);
    _u8(2);
    for (final f in [
      [0, 4, 0x85],
      [1, 4, 0x85],
    ]) {
      f.forEach(_u8);
    }
  }

  void compressed(int offset, double lat, double lng) {
    _u8(0x80 | (1 << 5) | (offset & 0x1F));
    _i32(semi(lat));
    _i32(semi(lng));
  }

  void session(int sport) {
    _u8(0x42); // definition, local 2
    _u8(0);
    _u8(0);
    _u16(18);
    _u8(2);
    for (final f in [
      [5, 1, 0x00],
      [6, 1, 0x00],
    ]) {
      f.forEach(_u8);
    }
    _u8(0x02);
    _u8(sport);
    _u8(0);
  }

  Uint8List build() {
    final data = _b.toBytes();
    final out = BytesBuilder()
      ..addByte(14)
      ..addByte(0x20)
      ..add(
        (ByteData(2)..setUint16(0, 2132, Endian.little)).buffer.asUint8List(),
      )
      ..add(
        (ByteData(
          4,
        )..setUint32(0, data.length, Endian.little)).buffer.asUint8List(),
      )
      ..add('.FIT'.codeUnits)
      ..add([0, 0])
      ..add(data)
      ..add([0, 0]); // file CRC, not checked
    return out.toBytes();
  }
}

/// Coimbatore, a few hundred metres north.
Uint8List sampleRide({int sport = 2, DateTime? start}) {
  final t0 = start ?? DateTime.utc(2026, 12, 20, 1);
  final w = FitWriter()..defineRecord();
  for (var i = 0; i < 60; i++) {
    w.record(t0.add(Duration(seconds: i * 2)), 11.0168 + i * 0.0001, 76.9558);
  }
  w.recordNoFix(t0.add(const Duration(seconds: 121)));
  w.session(sport);
  return w.build();
}

class _QuietSync extends SyncController {
  int calls = 0;
  @override
  SyncStatus build() => const SyncStatus();
  @override
  Future<void> syncNow({bool force = false, bool live = false}) async =>
      calls++;
}

void main() {
  group('FIT reader', () {
    test('reads time, position, altitude, speed and sport', () {
      final fit = decodeFit(sampleRide());
      expect(
        fit.points,
        hasLength(60),
        reason: 'the point without a fix is left out',
      );
      final p = fit.points.first;
      expect(p.timeUtc, DateTime.utc(2026, 12, 20, 1));
      expect(p.lat, closeTo(11.0168, 1e-6));
      expect(p.lng, closeTo(76.9558, 1e-6));
      expect(p.altitudeM, closeTo(400, 0.2));
      expect(p.speedMps, 6);
      expect(fit.sport, 2);
      expect(fit.isCycling, isTrue);
    });

    test('compressed timestamps count on from the last full one', () {
      final t0 = DateTime.utc(2026, 12, 20, 1);
      final w = FitWriter()
        ..defineRecord()
        ..record(t0, 11, 77)
        ..defineCompressed();
      final base = FitWriter.fitTime(t0) & 0x1F;
      w.compressed((base + 3) & 0x1F, 11.001, 77);
      final fit = decodeFit(w.build());
      expect(fit.points, hasLength(2));
      expect(fit.points.last.timeUtc, t0.add(const Duration(seconds: 3)));
    });

    test('refuses what is not a FIT file', () {
      expect(
        () => decodeFit(Uint8List.fromList(List.filled(40, 7))),
        throwsA(isA<FitFormatException>()),
      );
      final cut = sampleRide();
      expect(
        () => decodeFit(Uint8List.sublistView(cut, 0, 30)),
        throwsA(isA<FitFormatException>()),
      );
    });
  });

  group('FIT import', () {
    late AppDatabase db;
    late ProviderContainer c;
    late _QuietSync sync;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      sync = _QuietSync();
      c = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          currentUserIdProvider.overrideWithValue('u1'),
          riderWeightProvider.overrideWithValue(70),
          syncControllerProvider.overrideWith(() => sync),
        ],
      );
    });
    tearDown(() async {
      c.dispose();
      await db.close();
    });

    test('becomes a finished ride on the phone, then uploads', () async {
      final id = await c.read(rideImporterProvider).import(sampleRide());
      final ride = await (db.select(
        db.localRides,
      )..where((r) => r.id.equals(id))).getSingle();
      expect(ride.status, RideStatus.finished);
      expect(ride.title, isNull, reason: 'the rider names it');
      expect(ride.startedAt.toUtc(), DateTime.utc(2026, 12, 20, 1));
      expect(ride.summaryJson, contains('distance'));
      final points = await (db.select(
        db.localPoints,
      )..where((p) => p.rideId.equals(id))).get();
      expect(points, hasLength(60));
      expect(points.every((p) => p.source == 'file'), isTrue);
      expect(sync.calls, 1);
    });

    test('the same file twice is refused', () async {
      await c.read(rideImporterProvider).import(sampleRide());
      expect(
        () => c.read(rideImporterProvider).import(sampleRide()),
        throwsA(
          isA<RideImportException>().having(
            (e) => e.message,
            'message',
            contains('already'),
          ),
        ),
      );
    });

    test('a run or a broken file is refused in plain words', () async {
      expect(
        () => c.read(rideImporterProvider).import(sampleRide(sport: 1)),
        throwsA(isA<RideImportException>()),
      );
      expect(
        () => c.read(rideImporterProvider).import(Uint8List(3)),
        throwsA(isA<RideImportException>()),
      );
    });
  });
}
