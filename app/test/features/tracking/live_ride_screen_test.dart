import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/routing/router.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/core/widgets/map_view.dart';
import 'package:repsi_track/core/widgets/metrics.dart';
import 'package:repsi_track/features/rides/application/device_status.dart';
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
  LiveHarness(
    this.tester, {
    NetworkStatus? network,
    BatteryStatus? battery,
    Stream<NetworkStatus>? networks,
    Stream<BatteryStatus?>? batteries,
    List<Override> overrides = const [],
  }) {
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
        batteryProvider.overrideWith(
          (ref) => batteries ?? Stream.value(battery),
        ),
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
              networks ??
              (network == null ? const Stream.empty() : Stream.value(network)),
        ),
        ...overrides,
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
    // The ride outlives the screen, and its checks have a timer.
    c.dispose();
    // The database closes its streams on a timer.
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
    expect(
      find.textContaining('No internet. Your ride records'),
      findsOneWidget,
    );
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
    final h = LiveHarness(tester, battery: (percent: 16, charging: false));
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

    // Then it makes room for messages the rider can act on.
    await h.ride(40);
    await settle(tester);
    expect(find.textContaining('Ride recovered'), findsNothing);
    expect(find.textContaining('Battery at 16%'), findsOneWidget);
    await h.dispose();
  });

  testWidgets('standing still: says so and the ride clock stops', (
    tester,
  ) async {
    final h = LiveHarness(tester);
    await h.pump();
    await h.recorder.start();
    await h.ride(11);
    expect(find.text('RECORDING'), findsOneWidget);
    expect(find.text('±5 m'), findsOneWidget);

    // A minute at a red light: fixes keep coming, the place stays the same.
    for (var i = 0; i < 30; i++) {
      // Phones often claim a little speed while standing.
      h.gps.emit(fixAt(h.now, northM: 101, speedMps: 1.2));
      h.now = h.now.add(const Duration(seconds: 2));
    }
    await settle(tester);
    await h.recorder.drained;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('STANDING STILL'), findsOneWidget);
    final speed = tester.widget<MetricTile>(
      find.byWidgetPredicate((w) => w is MetricTile && w.label == 'Speed'),
    );
    expect(speed.value, '0.0');
    expect(h.state.phase, RecorderPhase.recording, reason: 'GPS stays on');
    expect(h.state.movingAt(h.now), const Duration(seconds: 20));
    expect(h.state.elapsedAt(h.now), greaterThan(const Duration(seconds: 70)));
    expect(await h.db.select(h.db.localPoints).get(), hasLength(11));

    h.gps.emit(fixAt(h.now, northM: 115, speedMps: 5));
    await tester.pump();
    await h.recorder.drained;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('RECORDING'), findsOneWidget);
    await h.dispose();
  });

  testWidgets('low battery: warns and offers to let the screen turn off', (
    tester,
  ) async {
    final h = LiveHarness(tester, battery: (percent: 16, charging: false));
    await h.pump();
    await h.recorder.start();
    await h.ride(3);
    await settle(tester);
    expect(find.textContaining('Battery at 16%'), findsOneWidget);
    await tester.tap(find.text('Let it'));
    await settle(tester);
    expect(find.textContaining('Battery at 16%'), findsNothing);
    expect(h.wake.last, isFalse);
    expect(h.state.phase, RecorderPhase.recording);
    await h.dispose();
  });

  testWidgets('on the charger: no battery warning', (tester) async {
    final h = LiveHarness(tester, battery: (percent: 16, charging: true));
    await h.pump();
    await h.recorder.start();
    await h.ride(3);
    await settle(tester);
    expect(find.text('16%'), findsOneWidget);
    expect(find.textContaining('Battery at'), findsNothing);
    await h.dispose();
  });

  testWidgets('a ride that never moved is not saved as 0.0 km', (tester) async {
    final h = LiveHarness(tester);
    await h.pump();
    await h.recorder.start();
    await h.ride(2);
    await h.recorder.pause();
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('Finish')).first);
    await settle(tester);
    expect(find.text('Nothing to save yet'), findsOneWidget);
    await tester.tap(find.text('Keep riding'));
    await settle(tester);
    expect(h.state.active, isTrue);
    await h.dispose();
  });

  testWidgets('Group without one clear group opens the Groups tab, and the '
      'ride goes on', (tester) async {
    final h = LiveHarness(tester);
    // Tabs as in the app: the ride screen lies on top of them.
    final router = GoRouter(
      initialLocation: Routes.home,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => shell,
          branches: [
            for (final tab in [Routes.home, Routes.groups])
              StatefulShellBranch(
                routes: [GoRoute(path: tab, builder: (_, _) => Text(tab))],
              ),
          ],
        ),
        GoRoute(
          path: Routes.liveRide,
          builder: (_, _) => const LiveRideScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await h.recorder.start();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.c,
        child: MaterialApp.router(theme: AppTheme.dark(), routerConfig: router),
      ),
    );
    unawaited(router.push(Routes.liveRide));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('Group'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(find.text(Routes.groups), findsOneWidget);
    expect(find.byType(LiveRideScreen), findsNothing);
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

  testWidgets('a record attempt has Checkpoint instead of Pause', (
    tester,
  ) async {
    final h = LiveHarness(tester);
    await h.recorder.start(attempt: 'K2K');
    await h.pump();
    await h.ride(11);
    expect(find.text('Pause'), findsNothing);
    h.now = h.now.add(const Duration(hours: 30));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('30:00:22'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Checkpoint').first);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Add to log'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('log-place')), 'Nagpur');
    await tester.ensureVisible(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Save'));
    await settle(tester);
    final e = await h.db.select(h.db.localLogEntries).getSingle();
    expect(e.place, 'Nagpur');
    expect(e.distanceM, closeTo(100, 0.5));

    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.bySemanticsLabel('Finish').first);
    await settle(tester);
    expect(find.text('Discard ride'), findsNothing);
    await h.dispose();
  });
}
