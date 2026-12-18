import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/core/widgets/map_view.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/rides/application/preflight.dart';
import 'package:repsi_track/features/rides/application/screen_wake.dart';
import 'package:repsi_track/features/rides/presentation/live_ride_screen.dart';
import 'package:repsi_track/features/tracking/application/location_access_providers.dart';
import 'package:repsi_track/features/tracking/application/ride_recorder.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';

import 'track_helpers.dart';

/// Lets async taps (Drift writes, stream cancels) finish; the screen has a
/// 1-second ticker, so pumpAndSettle would never return.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 20));
  }
}

/// Live ride screen on a 412×915 phone with fake GPS, an in-memory database
/// and a controllable clock.
class LiveHarness {
  LiveHarness(this.tester, {NetworkStatus? network}) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        mapTilesEnabledProvider.overrideWithValue(false),
        previewDataProvider.overrideWithValue(false),
        supabaseClientProvider.overrideWithValue(null),
        locationProviderProvider.overrideWithValue(gps),
        clockProvider.overrideWithValue(() => now),
        riderWeightProvider.overrideWithValue(null),
        screenWakeProvider.overrideWithValue((on) async => wake.add(on)),
        // Never the real permission plugins: their platform calls never
        // complete under the widget-test clock.
        locationAccessServiceProvider.overrideWithValue(FakeLocationAccess()),
        notificationAccessServiceProvider.overrideWithValue(
          FakeNotificationAccess(),
        ),
        // Never the real monitor: it probes the internet and, during a
        // ride, re-checks on a 15 s timer.
        networkStatusProvider.overrideWith(
          (ref) =>
              network == null ? const Stream.empty() : Stream.value(network),
        ),
      ],
    );
    addTearDown(c.dispose);
  }

  final WidgetTester tester;
  final gps = FakeGps();

  /// Every "keep the screen on" request, in order.
  final wake = <bool>[];
  late final AppDatabase db;
  late final ProviderContainer c;
  var now = DateTime.utc(2026, 12, 18, 6);

  RideRecorder get recorder => c.read(rideRecorderProvider.notifier);
  RecorderState get state => c.read(rideRecorderProvider);

  Future<void> pump() => tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: AppTheme.dark(), home: const LiveRideScreen()),
    ),
  );

  /// [count] fixes 10 m apart, 2 s apart, heading north.
  Future<void> ride(int count) async {
    for (var i = 0; i < count; i++) {
      gps.emit(fixAt(now, northM: i * 10.0, speedMps: 5));
      now = now.add(const Duration(seconds: 2));
    }
    await tester.pump();
    await recorder.drained;
    await tester.pump();
  }

  Future<void> dispose() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  testWidgets('live screen shows the real ride and pauses/resumes it', (
    tester,
  ) async {
    final h = LiveHarness(tester);
    await h.pump();
    expect(find.text('No ride in progress'), findsOneWidget);

    await h.recorder.start();
    await tester.pump();
    expect(find.textContaining('Finding GPS'), findsOneWidget);
    expect(find.textContaining('Preview'), findsNothing);

    await h.ride(11);
    expect(find.text('0.10'), findsOneWidget); // km
    expect(find.textContaining('Finding GPS'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Pause').first);
    await settle(tester);
    expect(h.state.phase, RecorderPhase.paused);
    expect(find.text('PAUSED'), findsOneWidget);
    expect(h.gps.listening, isFalse);

    await tester.tap(find.bySemanticsLabel('Resume').first);
    await settle(tester);
    expect(h.state.phase, RecorderPhase.recording);
    expect(h.gps.listening, isTrue);
    expect(tester.takeException(), isNull);
    await h.dispose();
  });

  testWidgets('offline: keeps recording, shows Offline and points waiting', (
    tester,
  ) async {
    final h = LiveHarness(
      tester,
      network: const NetworkStatus(
        kind: NetworkKind.none,
        internetReachable: false,
      ),
    );
    await h.pump();
    await h.recorder.start();
    await h.ride(11);
    await settle(tester);

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Online'), findsNothing);
    expect(find.text('0.10'), findsOneWidget);
    expect(await h.db.select(h.db.localPoints).get(), hasLength(11));
    expect(tester.takeException(), isNull);
    await h.dispose();
  });

  testWidgets('online: status strip says Online', (tester) async {
    final h = LiveHarness(
      tester,
      network: const NetworkStatus(
        kind: NetworkKind.mobile,
        internetReachable: true,
      ),
    );
    await h.pump();
    await h.recorder.start();
    await h.ride(3);
    await settle(tester);
    expect(find.text('Online'), findsOneWidget);
    await h.dispose();
  });

  testWidgets('GPS lost: ride auto-pauses, says why, Resume restarts it', (
    tester,
  ) async {
    final h = LiveHarness(tester);
    await h.pump();
    await h.recorder.start();
    await h.ride(5);

    h.gps.fail(Exception('Location services are disabled'));
    await settle(tester);
    await h.recorder.drained;
    await settle(tester);

    expect(h.state.phase, RecorderPhase.paused);
    expect(find.textContaining('Location is turned off'), findsOneWidget);
    expect(find.textContaining('Ride paused.'), findsOneWidget);
    expect(find.text('PAUSED'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Resume'));
    await settle(tester);
    expect(h.state.phase, RecorderPhase.recording);
    expect(h.state.gpsIssue, isNull);
    expect(find.textContaining('Location is turned off'), findsNothing);
    expect(tester.takeException(), isNull);
    await h.dispose();
  });

  testWidgets('recovered ride after an app kill shows the recovery note', (
    tester,
  ) async {
    final h = LiveHarness(tester);
    await h.recorder.start();
    await h.ride(4);
    // Simulate the process dying: a fresh recorder over the same database.
    h.c.invalidate(rideRecorderProvider);
    await h.recorder.restore();
    await h.pump();
    await h.ride(1);
    await settle(tester);
    expect(find.textContaining('Ride recovered'), findsOneWidget);
    expect(h.state.phase, RecorderPhase.recording);
    await h.dispose();
  });

  group('Keep screen on', () {
    testWidgets('on while recording, off when paused and when leaving', (
      tester,
    ) async {
      final h = LiveHarness(tester);
      await h.pump();
      expect(h.wake, isNot(contains(true)), reason: 'no ride yet');

      await h.recorder.start();
      await settle(tester);
      expect(h.wake.last, isTrue);

      await h.recorder.pause();
      await settle(tester);
      expect(h.wake.last, isFalse);

      await h.recorder.resume();
      await settle(tester);
      expect(h.wake.last, isTrue);

      await h.dispose();
      expect(h.wake.last, isFalse);
    });

    testWidgets('never keeps it on when the switch is off', (tester) async {
      final h = LiveHarness(tester);
      h.c
          .read(rideOptionsProvider.notifier)
          .set(const RideOptions(keepScreenOn: false));
      await h.pump();
      await h.recorder.start();
      await h.ride(3);
      await settle(tester);
      expect(h.wake, isNot(contains(true)));
      await h.dispose();
    });

    testWidgets('asked again on return: Android may have rebuilt the screen', (
      tester,
    ) async {
      final h = LiveHarness(tester);
      await h.pump();
      await h.recorder.start();
      await settle(tester);
      h.wake.clear();
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await settle(tester);
      expect(h.wake, [true]);
      await h.dispose();
    });
  });
}
