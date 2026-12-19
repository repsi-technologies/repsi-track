import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/features/evidence/application/evidence_providers.dart';
import 'package:repsi_track/features/evidence/domain/log_entry.dart';
import 'package:repsi_track/features/tracking/application/location_access_providers.dart';
import 'package:repsi_track/features/tracking/application/ride_recorder.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';
import 'package:repsi_track/features/tracking/domain/location_provider.dart';

import '../tracking/track_helpers.dart';

/// A record attempt (ADR-022): the clock never stops, recording carries on by
/// itself, and the ride leaves the phone as GPX, KML and a log book.
void main() {
  late AppDatabase db;
  late FakeGps gps;
  late DateTime now;
  late Directory dir;
  late List<(File, String)> shared;

  ProviderContainer boot() {
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        locationProviderProvider.overrideWithValue(gps),
        clockProvider.overrideWithValue(() => now),
        riderWeightProvider.overrideWithValue(null),
        currentUserIdProvider.overrideWithValue('u1'),
        locationAccessServiceProvider.overrideWithValue(FakeLocationAccess()),
        notificationAccessServiceProvider.overrideWithValue(
          FakeNotificationAccess(),
        ),
        exportDirProvider.overrideWithValue(() async => dir),
        shareFileProvider.overrideWithValue(
          (file, type) async => shared.add((file, type)),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  RideRecorder rec(ProviderContainer c) =>
      c.read(rideRecorderProvider.notifier);
  RecorderState state(ProviderContainer c) => c.read(rideRecorderProvider);

  Future<void> settle(ProviderContainer c) async {
    await Future<void>.delayed(Duration.zero);
    await rec(c).drained;
  }

  /// Fixes every 2 s, [stepM] apart, northwards.
  Future<void> ride(
    ProviderContainer c,
    int fixes, {
    double fromM = 0,
    double stepM = 10,
  }) async {
    for (var i = 0; i < fixes; i++) {
      gps.emit(fixAt(now, northM: fromM + i * stepM, speedMps: stepM / 2));
      now = now.add(const Duration(seconds: 2));
    }
    await settle(c);
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    gps = FakeGps();
    now = DateTime.utc(2026, 12, 19, 6);
    dir = Directory.systemTemp.createTempSync('evidence');
    shared = [];
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('has no pause, and its clock counts every minute', () async {
    final c = boot();
    await rec(c).start(attempt: 'K2K');
    await ride(c, 5);
    await rec(c).pause();
    expect(state(c).phase, RecorderPhase.recording);
    now = now.add(const Duration(hours: 8));
    expect(state(c).elapsedAt(now), const Duration(hours: 8, seconds: 10));
  });

  test('a standing rider leaves a point a minute, but no distance', () async {
    final c = boot();
    await rec(c).start(attempt: 'K2K');
    await ride(c, 11); // 100 m
    final before = state(c);
    final points = before.track.length; // the list itself grows
    // Ten minutes of GPS wandering a few metres.
    for (var i = 0; i < 300; i++) {
      gps.emit(fixAt(now, northM: 100 + (i % 3).toDouble(), speedMps: 0));
      now = now.add(const Duration(seconds: 2));
    }
    await settle(c);
    final s = state(c);
    expect(s.track.length - points, inInclusiveRange(9, 10));
    expect(s.distanceM, before.distanceM);
    expect(s.movingTime, before.movingTime);
    expect(s.standsStill(now), isTrue);
  });

  test('an ordinary ride stores nothing while standing', () async {
    final c = boot();
    await rec(c).start();
    await ride(c, 3);
    now = now.add(const Duration(minutes: 5));
    await ride(c, 3, fromM: 21, stepM: 0);
    expect(state(c).track, hasLength(3));
  });

  test('location off: keeps listening and carries on by itself', () async {
    final c = boot();
    await rec(c).start(attempt: 'K2K');
    await ride(c, 5);
    gps.fail('location service disabled');
    await settle(c);
    expect(state(c).phase, RecorderPhase.recording);
    expect(state(c).gpsIssue, contains('turned off'));
    expect(gps.listening, isTrue);

    now = now.add(const Duration(minutes: 3));
    await ride(c, 5, fromM: 500);
    expect(state(c).gpsIssue, isNull);
    expect(state(c).track, hasLength(10));
    expect(gps.starts, 1);
  });

  test('a location request that died starts again on screen', () async {
    final c = boot();
    await rec(c).start(attempt: 'K2K');
    await ride(c, 5);
    gps.fail('location service disabled');
    await settle(c);
    now = now.add(const Duration(seconds: 3));

    gps.readiness = ProviderReadiness.servicesDisabled;
    await rec(c).onForeground();
    expect(gps.starts, 1, reason: 'location is still off');

    gps.readiness = ProviderReadiness.ready;
    await rec(c).onForeground();
    expect(gps.starts, 2);
    await ride(c, 5, fromM: 60);
    expect(state(c).track, hasLength(10));
    now = now.add(const Duration(minutes: 5)); // a tunnel
    await rec(c).onForeground();
    expect(gps.starts, 2, reason: 'a working request is left alone');
  });

  test('a phone off for 20 hours carries on; nothing is deducted', () async {
    final first = boot();
    final id = await rec(first).start(attempt: 'K2K');
    await ride(first, 5); // 40 m
    first.dispose();

    now = now.add(const Duration(hours: 20));
    final c = boot();
    expect(await rec(c).restore(), isTrue);
    expect(state(c).attempt, 'K2K');
    expect(state(c).phase, RecorderPhase.recording);
    expect(state(c).stale, isFalse);
    await ride(c, 5, fromM: 1000);
    await rec(c).finish();

    final e = (await c
        .read(evidenceStoreProvider)
        .evidence(id, now: now, utcOffset: Duration.zero))!;
    expect(e.elapsed, const Duration(hours: 20, seconds: 20));
    expect(e.gaps, hasLength(1), reason: 'the hole is shown, not hidden');
    expect(e.gaps.single.movedM, closeTo(960, 2));
    expect(e.segmentStarts, [0, 5]);
  });

  test('a ride of 300,000 points is recovered and still counts', () async {
    const n = 300000;
    final started = now;
    await db
        .into(db.localRides)
        .insert(
          LocalRidesCompanion.insert(
            id: 'long',
            userId: const Value('u1'),
            status: RideStatus.recording,
            startedAt: started,
            updatedAt: started,
            attempt: const Value('K2K'),
          ),
        );
    await db.batch(
      (b) => b.insertAll(db.localPoints, [
        for (var i = 0; i < n; i++)
          LocalPointsCompanion.insert(
            id: 'p$i',
            rideId: 'long',
            recordedAt: started.add(Duration(seconds: i * 3)),
            lat: 34 - i * 12 / 111195,
            lng: 77.59,
            accuracyM: 5,
            source: 'phone',
            uploadState: const Value(UploadState.acked),
          ),
      ]),
    );
    now = started.add(const Duration(seconds: n * 3));
    final c = boot();
    final clock = Stopwatch()..start();
    expect(await rec(c).restore(), isTrue);
    final restored = clock.elapsedMilliseconds;
    clock.reset();
    expect(await db.watchPendingPointCount('u1').first, 0);
    // ignore: avoid_print
    print(
      'recovered in $restored ms, counted in ${clock.elapsedMilliseconds} ms',
    );
    expect(state(c).distanceM, closeTo(12.0 * (n - 1), 100));
    expect(state(c).phase, RecorderPhase.recording);
  });

  test('log entries carry the time and place of the tap', () async {
    final c = boot();
    final id = await rec(c).start(attempt: 'K2K');
    await ride(c, 11);
    final log = c.read(evidenceControllerProvider);
    final tapped = now;
    final moment = log.capture(LogKind.checkpoint)!;
    now = now.add(const Duration(minutes: 4)); // typing
    await log.save(
      id,
      moment,
      kind: LogKind.checkpoint,
      place: ' Nagpur ',
      witnessName: 'A. Rao',
    );
    final e = (await c.read(evidenceStoreProvider).watchLog(id).first).single;
    expect(e.at, tapped);
    expect(e.place, 'Nagpur');
    expect(e.distanceM, closeTo(100, 0.5));
    expect(e.hasPosition, isTrue);

    now = now.add(const Duration(seconds: 20));
    expect(
      log.capture(LogKind.checkpoint)!.hasPosition,
      isFalse,
      reason: 'an old fix is not where the rider is now',
    );
  });

  test('exports all three files while the ride is still going', () async {
    final c = boot();
    final id = await rec(c).start(attempt: 'Kashmir to Kanyakumari');
    await ride(c, 11);
    final log = c.read(evidenceControllerProvider);
    for (final f in EvidenceFormat.values) {
      await log.export(id, f);
    }
    expect(shared, hasLength(3));
    expect(shared.first.$1.path, contains('Kashmir-to-Kanyakumari-'));
    final gpx = await shared.first.$1.readAsString();
    expect('<trkpt'.allMatches(gpx), hasLength(11));
    expect(gpx, contains('<time>2026-12-19T06:00:20Z</time>'));
    expect(gpx, isNot(contains('<name>Finish</name>')));
    expect(
      await shared.last.$1.readAsString(),
      contains('Not finished; exported at'),
    );
    expect(state(c).phase, RecorderPhase.recording);
  });
}
