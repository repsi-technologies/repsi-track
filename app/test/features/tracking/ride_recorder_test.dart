import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/features/tracking/application/location_access_providers.dart';
import 'package:repsi_track/features/tracking/application/ride_recorder.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';
import 'package:repsi_track/features/tracking/domain/location_access.dart';
import 'package:repsi_track/features/tracking/domain/location_provider.dart';

import 'track_helpers.dart';

void main() {
  late AppDatabase db;
  late FakeGps gps;
  late FakeLocationAccess access;
  late FakeNotificationAccess notifications;
  late DateTime now;
  late bool onScreenOnly;

  ProviderContainer boot() {
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        locationProviderProvider.overrideWithValue(gps),
        recordsOnlyOnScreenProvider.overrideWithValue(onScreenOnly),
        clockProvider.overrideWithValue(() => now),
        riderWeightProvider.overrideWithValue(70),
        currentUserIdProvider.overrideWithValue('u1'),
        locationAccessServiceProvider.overrideWithValue(access),
        notificationAccessServiceProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  RideRecorder rec(ProviderContainer c) =>
      c.read(rideRecorderProvider.notifier);

  /// Sends fixes 2 s apart moving north at 5 m/s, advancing the clock.
  Future<void> ride(
    ProviderContainer c, {
    required int fixes,
    double fromM = 0,
  }) async {
    for (var i = 0; i < fixes; i++) {
      gps.emit(fixAt(now, northM: fromM + i * 10.0, speedMps: 5));
      now = now.add(const Duration(seconds: 2));
    }
    await Future<void>.delayed(Duration.zero);
    await rec(c).drained;
  }

  Future<int> storedPoints() async =>
      (await db.select(db.localPoints).get()).length;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    gps = FakeGps();
    onScreenOnly = false;
    access = FakeLocationAccess();
    notifications = FakeNotificationAccess();
    now = DateTime.utc(2026, 12, 18, 6);
  });
  tearDown(() => db.close());

  test('start → ride → finish stores every point and the summary', () async {
    final c = boot();
    final id = await rec(c).start();
    expect(gps.listening, isTrue);
    expect(c.read(rideRecorderProvider).phase, RecorderPhase.recording);

    await ride(c, fixes: 11);
    final s = c.read(rideRecorderProvider);
    expect(await storedPoints(), 11);
    expect(s.distanceM, closeTo(100, 0.5));
    expect(s.track, hasLength(11));
    expect(s.speedMps, greaterThan(0));

    now = now.add(const Duration(seconds: 8));
    expect(await rec(c).finish(), id);
    expect(gps.listening, isFalse);
    expect(c.read(rideRecorderProvider).phase, RecorderPhase.idle);

    final row = await db.select(db.localRides).getSingle();
    expect(row.status, RideStatus.finished);
    final summary = jsonDecode(row.summaryJson!) as Map<String, dynamic>;
    expect(summary['distance_m'], closeTo(100, 0.5));
    expect(summary['moving_time_s'], 20);
    expect(summary['elapsed_time_s'], 30);
    expect(summary['point_count'], 11);
    expect(summary['calories_kcal'], isNotNull);
  });

  test('poor fixes are not stored but update the GPS indicator', () async {
    final c = boot();
    await rec(c).start();
    gps.emit(fixAt(now, accuracyM: 60));
    await Future<void>.delayed(Duration.zero);
    await rec(c).drained;
    expect(await storedPoints(), 0);
    expect(c.read(rideRecorderProvider).lastAccuracyM, 60);
  });

  test('the position from before the start is not part of the ride', () async {
    final c = boot();
    final rec = c.read(rideRecorderProvider.notifier);
    await rec.start();
    // What the phone still remembered from 10 minutes and 800 m ago.
    gps.emit(fixAt(now.subtract(const Duration(minutes: 10)), northM: -800));
    await pumpEventQueue();
    await rec.drained;
    expect(c.read(rideRecorderProvider).track, isEmpty);
    expect(c.read(rideRecorderProvider).lastFix, isNull);
    gps.emit(fixAt(now));
    await pumpEventQueue();
    await rec.drained;
    expect(c.read(rideRecorderProvider).track, hasLength(1));
    expect(c.read(rideRecorderProvider).distanceM, 0);
  });

  test('a phone with a wrong clock still records', () async {
    final c = boot();
    final rec = c.read(rideRecorderProvider.notifier);
    await rec.start();
    now = now.add(const Duration(seconds: 12));
    gps.emit(fixAt(now.subtract(const Duration(minutes: 3))));
    await pumpEventQueue();
    await rec.drained;
    expect(c.read(rideRecorderProvider).track, hasLength(1));
  });

  test('a GPS jump does not move the rider for the group', () async {
    final c = boot();
    final rec = c.read(rideRecorderProvider.notifier);
    await rec.start();
    gps.emit(fixAt(now));
    gps.emit(fixAt(now.add(const Duration(seconds: 2)), northM: 900));
    await pumpEventQueue();
    await rec.drained;
    final s = c.read(rideRecorderProvider);
    expect(s.track, hasLength(1));
    expect(s.lastFix!.lat, closeTo(12.97, 1e-6));
  });

  test('start asks again when only approximate location is allowed', () async {
    access.isPrecise = false;
    await boot().read(rideRecorderProvider.notifier).start();
    expect(access.requests, 1);
  });

  test('on the website a ride carries on after the phone was locked', () async {
    onScreenOnly = true;
    final c = boot();
    await rec(c).start();
    await ride(c, fixes: 3); // 20 m, then the screen locks
    now = now.add(const Duration(minutes: 1));
    await rec(c).onForeground();
    expect(gps.starts, 2);
    expect(c.read(rideRecorderProvider).phase, RecorderPhase.recording);
    await ride(c, fixes: 2, fromM: 320); // 300 m on
    expect(c.read(rideRecorderProvider).distanceM, closeTo(330, 1));
    expect(await storedPoints(), 5);

    await rec(c).pause();
    await rec(c).onForeground();
    expect(gps.listening, isFalse, reason: 'a paused ride stays paused');
  });

  test('in the apps coming back on screen leaves the GPS alone', () async {
    final c = boot();
    await rec(c).start();
    await rec(c).onForeground();
    expect(gps.starts, 1);
  });

  test('pause stops GPS; the gap while paused is not distance', () async {
    final c = boot();
    await rec(c).start();
    await ride(c, fixes: 3); // 20 m
    await rec(c).pause();
    expect(gps.listening, isFalse);
    expect(
      (await db.select(db.localRides).getSingle()).status,
      RideStatus.paused,
    );

    now = now.add(const Duration(minutes: 10));
    await rec(c).resume();
    expect(gps.listening, isTrue);
    await ride(c, fixes: 3, fromM: 4000); // moved 4 km while paused
    final s = c.read(rideRecorderProvider);
    expect(s.distanceM, closeTo(40, 0.5));
    expect(await storedPoints(), 6);

    await rec(c).finish();
    final row = await db.select(db.localRides).getSingle();
    final summary = jsonDecode(row.summaryJson!) as Map<String, dynamic>;
    // 6 s riding + 10 min paused + 6 s riding → 12 s elapsed.
    expect(summary['elapsed_time_s'], 12);
  });

  test('a killed app rebuilds the ride and keeps recording', () async {
    final first = boot();
    final id = await rec(first).start();
    await ride(first, fixes: 11);
    final before = first.read(rideRecorderProvider).distanceM;
    first.dispose(); // app killed mid-ride

    final second = boot();
    expect(await rec(second).restore(), isTrue);
    final s = second.read(rideRecorderProvider);
    expect(s.rideId, id);
    expect(s.recoveredAt, isNotNull);
    expect(s.phase, RecorderPhase.recording);
    expect(s.distanceM, closeTo(before, 0.01));
    expect(gps.listening, isTrue);

    await ride(second, fixes: 2, fromM: 110);
    expect(await storedPoints(), 13);
  });

  test('a ride abandoned for over 6 h is offered for finishing', () async {
    final first = boot();
    await rec(first).start();
    await ride(first, fixes: 5);
    final lastFix = now.subtract(const Duration(seconds: 2));
    first.dispose();

    now = now.add(const Duration(hours: 7));
    final second = boot();
    await rec(second).restore();
    final s = second.read(rideRecorderProvider);
    expect(s.stale, isTrue);
    expect(s.phase, RecorderPhase.paused);
    expect(gps.listening, isFalse);

    await rec(second).finish();
    final row = await db.select(db.localRides).getSingle();
    expect(row.endedAt!.toUtc(), lastFix); // not 7 h later
  });

  test('discard keeps points until the server has them', () async {
    final c = boot();
    await rec(c).start();
    await ride(c, fixes: 3);
    await rec(c).discard();
    expect(
      (await db.select(db.localRides).getSingle()).status,
      RideStatus.discarded,
    );
    expect(await storedPoints(), 3);
    expect(c.read(rideRecorderProvider).active, isFalse);
  });

  test('losing location mid-ride auto-pauses with a warning', () async {
    final c = boot();
    await rec(c).start();
    await ride(c, fixes: 3);
    gps.fail(Exception('Location services are disabled'));
    await Future<void>.delayed(Duration.zero);
    await rec(c).drained;
    final s = c.read(rideRecorderProvider);
    expect(s.phase, RecorderPhase.paused);
    expect(s.gpsIssue, contains('turned off'));
    expect(gps.listening, isFalse);
    expect(
      (await db.select(db.localRides).getSingle()).status,
      RideStatus.paused,
    );

    await rec(c).retryGps(); // resumes
    expect(c.read(rideRecorderProvider).phase, RecorderPhase.recording);
    expect(c.read(rideRecorderProvider).gpsIssue, isNull);
    expect(gps.starts, 2);
  });

  Future<ProviderContainer> pausedByRevokedPermission() async {
    final c = boot();
    await rec(c).start();
    await ride(c, fixes: 3);
    gps.fail(
      Exception("User denied permissions to access the device's location."),
    );
    await Future<void>.delayed(Duration.zero);
    await rec(c).drained;
    expect(c.read(rideRecorderProvider).gpsIssue, contains('removed'));
    return c;
  }

  test('Resume asks for a removed location permission again', () async {
    final c = await pausedByRevokedPermission();
    gps.readiness = ProviderReadiness.permissionDenied;
    access.onRequest = () => gps.readiness = ProviderReadiness.ready;

    await rec(c).retryGps(); // the banner's Resume
    final s = c.read(rideRecorderProvider);
    expect(access.requests, 1);
    expect(s.phase, RecorderPhase.recording);
    expect(s.gpsIssue, isNull);
    expect(gps.starts, 2);
  });

  test('Resume stays paused when the rider says no again', () async {
    final c = await pausedByRevokedPermission();
    gps.readiness = ProviderReadiness.permissionDenied;

    await rec(c).resume(); // the big Resume button
    final s = c.read(rideRecorderProvider);
    expect(access.requests, 1);
    expect(s.phase, RecorderPhase.paused);
    expect(s.gpsIssue, contains('needed to keep recording'));
    expect(gps.starts, 1, reason: 'GPS must not restart without permission');
    expect(
      (await db.select(db.localRides).getSingle()).status,
      RideStatus.paused,
    );
  });

  test('Resume opens Settings when Android no longer asks', () async {
    final c = await pausedByRevokedPermission();
    gps.readiness = ProviderReadiness.permissionDeniedForever;

    await rec(c).retryGps();
    expect(access.requests, 0);
    expect(access.settingsOpened, 1);
    expect(c.read(rideRecorderProvider).phase, RecorderPhase.paused);
    expect(c.read(rideRecorderProvider).gpsIssue, contains('Settings'));
  });

  test('start asks for the notification permission when Android can', () async {
    final c = boot();
    notifications
      ..status = LocationAccess.denied
      ..answer = LocationAccess.denied; // rider says no
    await rec(c).start();
    expect(notifications.requests, 1);
    expect(c.read(rideRecorderProvider).phase, RecorderPhase.recording);
  });

  test(
    'start does not ask again once notifications are allowed or blocked',
    () async {
      for (final status in [LocationAccess.granted, LocationAccess.blocked]) {
        notifications = FakeNotificationAccess()..status = status;
        final c = boot();
        await rec(c).start();
        expect(notifications.requests, 0, reason: '$status');
        await rec(c).discard();
      }
    },
  );

  test('no ride is created when location is not allowed', () async {
    final c = boot();
    gps.readiness = ProviderReadiness.permissionDenied;
    await expectLater(rec(c).start(), throwsA(isA<RideStartException>()));
    expect(await db.select(db.localRides).get(), isEmpty);
  });

  test('only one ride at a time', () async {
    final c = boot();
    await rec(c).start();
    await expectLater(rec(c).start(), throwsStateError);
  });
}
