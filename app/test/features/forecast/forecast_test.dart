import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/core/prefs/ride_prefs.dart';
import 'package:repsi_track/features/forecast/application/forecast_providers.dart';
import 'package:repsi_track/features/forecast/domain/battery_drain.dart';
import 'package:repsi_track/features/forecast/domain/forecast_text.dart';
import 'package:repsi_track/features/forecast/domain/ride_forecast.dart';
import 'package:repsi_track/features/forecast/domain/sun.dart';
import 'package:repsi_track/features/rides/application/device_status.dart';
import 'package:repsi_track/features/routes/application/route_follow.dart';
import 'package:repsi_track/features/routes/domain/route_follower.dart';
import 'package:repsi_track/features/safety/application/ride_warner.dart';
import 'package:repsi_track/features/safety/application/ride_watch.dart';
import 'package:repsi_track/features/safety/data/ride_alerts.dart';
import 'package:repsi_track/features/voice/application/voice_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../safety/ride_watch_test.dart'
    show FakeAlerts, FakeSpeaker, FixedPrefs;
import '../tracking/live_ride_screen_test.dart' show LiveHarness, settle;
import '../tracking/track_helpers.dart';

void main() {
  const bengaluru = GeoPoint(12.97, 77.59);

  group('sunset', () {
    void near(GeoPoint at, DateTime now, DateTime want) {
      final got = nextSunset(at, now)!;
      expect(
        got.difference(want).inMinutes.abs(),
        lessThanOrEqualTo(3),
        reason: 'got $got, want $want',
      );
    }

    test('matches the almanac to a few minutes', () {
      near(
        bengaluru,
        DateTime.utc(2026, 12, 18, 6),
        DateTime.utc(2026, 12, 18, 12, 27),
      );
      near(
        const GeoPoint(28.61, 77.21), // Delhi, 19:22 IST
        DateTime.utc(2026, 6, 21, 3),
        DateTime.utc(2026, 6, 21, 13, 52),
      );
      near(
        const GeoPoint(40.71, -74.01), // New York, 16:31 EST
        DateTime.utc(2026, 12, 18, 14),
        DateTime.utc(2026, 12, 18, 21, 31),
      );
    });

    test('after sunset it is tomorrow\'s; never in polar summer', () {
      near(
        bengaluru,
        DateTime.utc(2026, 12, 18, 13),
        DateTime.utc(2026, 12, 19, 12, 27),
      );
      expect(
        nextSunset(const GeoPoint(78.2, 15.6), DateTime.utc(2026, 6, 21)),
        isNull,
      );
    });
  });

  group('battery', () {
    final t0 = DateTime.utc(2026, 12, 18, 6);
    DateTime at(int min) => t0.add(Duration(minutes: min));

    test('counts from the first change, over enough time', () {
      final d = BatteryDrain()
        ..add(at(0), 80, charging: false)
        ..add(at(1), 79, charging: false)
        ..add(at(7), 78, charging: false);
      expect(d.perHour(at(7)), isNull, reason: 'one percent says nothing');
      d
        ..add(at(13), 77, charging: false)
        ..add(at(19), 76, charging: false);
      expect(d.perHour(at(19)), closeTo(10, 0.01));
      // 76% down to 2% at 10% an hour.
      expect(d.emptyAt(at(19)), at(19 + 444));
    });

    test('slows down when the next percent is overdue', () {
      final d = BatteryDrain();
      for (var i = 0; i <= 4; i++) {
        d.add(at(i * 6), 80 - i, charging: false);
      }
      expect(d.perHour(at(66)), closeTo(4, 0.01));
    });

    test('starts again after charging', () {
      final d = BatteryDrain();
      for (var i = 0; i <= 4; i++) {
        d.add(at(i * 6), 80 - i, charging: false);
      }
      d.add(at(30), 76, charging: true);
      expect(d.perHour(at(31)), isNull);
      expect(d.emptyAt(at(31)), isNull);
    });
  });

  group('forecast', () {
    final now = DateTime.utc(2026, 12, 18, 8);
    RideForecast f({
      double? remaining = 80000,
      Duration battery = const Duration(hours: 10),
      Duration sunset = const Duration(hours: 10),
      int percent = 50,
      bool charging = false,
    }) => RideForecast.from(
      now: now,
      distanceM: 40000,
      elapsed: const Duration(hours: 2),
      avgMovingMps: 20 / 3.6,
      remainingM: remaining,
      destination: 'Hampi',
      sunsetAt: now.add(sunset),
      batteryEndsAt: now.add(battery),
      batteryPercent: percent,
      charging: charging,
    );

    test('pace counts breaks, but not one long lunch twice', () {
      double? pace(double m, int minutes) => RideForecast.paceMps(
        distanceM: m,
        elapsed: Duration(minutes: minutes),
        avgMovingMps: 5,
      );
      expect(pace(1500, 30), isNull);
      expect(pace(3000, 9), isNull);
      expect(pace(14400, 60), 4);
      expect(pace(6000, 60), 3, reason: 'never under 60% of moving speed');
    });

    test('arrival, and what the distance will say by then', () {
      final x = f(battery: const Duration(hours: 3));
      expect(x.arrivesAt, now.add(const Duration(hours: 4)));
      expect(x.arrivesAtM, 120000);
      expect(x.batteryEndsAtM, closeTo(100000, 1));
      expect(
        ForecastText.battery(x),
        'Your phone runs out at about km 100, 20 km before Hampi. Letting the screen turn off saves the most.',
      );
    });

    test('battery: warned with some margin, not when charging', () {
      expect(f().batteryShort(now), isFalse);
      expect(f(battery: const Duration(hours: 3)).batteryShort(now), isTrue);
      expect(
        f(battery: const Duration(hours: 4, minutes: 20)).batteryShort(now),
        isTrue,
      );
      expect(
        f(battery: const Duration(hours: 3), charging: true).batteryShort(now),
        isFalse,
      );
    });

    test('battery without a route: only when nearly empty', () {
      const soon = Duration(hours: 1);
      expect(f(remaining: null, battery: soon).batteryShort(now), isFalse);
      expect(
        f(remaining: null, battery: soon, percent: 20).batteryShort(now),
        isTrue,
      );
    });

    test('dark: only when arriving after sunset the same day', () {
      expect(f().dark(now), isFalse);
      expect(f(sunset: const Duration(hours: 3)).dark(now), isTrue);
      expect(
        f(sunset: const Duration(hours: 3), remaining: null).dark(now),
        isFalse,
      );
      expect(
        f(sunset: const Duration(hours: 3), remaining: 900000).dark(now),
        isFalse,
        reason: 'two days away',
      );
    });
  });

  for (final onScreen in [true, false]) {
    testWidgets('battery and daylight are warned about once '
        '(app on screen: $onScreen)', (t) async {
      SharedPreferences.setMockInitialValues({});
      final alerts = FakeAlerts(), speaker = FakeSpeaker();
      final battery = StreamController<BatteryStatus?>.broadcast();
      addTearDown(battery.close);
      final h = LiveHarness(
        t,
        batteries: battery.stream,
        overrides: [
          ridePrefsProvider.overrideWith(() => FixedPrefs(const RidePrefs())),
          rideAlertsProvider.overrideWithValue(alerts),
          speakerProvider.overrideWithValue(speaker),
          appOnScreenProvider.overrideWithValue(() => onScreen),
        ],
      );
      h.c
        ..listen(rideForecastProvider, (_, _) {})
        ..listen(routeFollowProvider, (_, _) {});
      // 15:30 in Bengaluru, sunset 17:57, and 60 km to go at 18 km/h.
      h.now = DateTime.utc(2026, 12, 18, 10);
      await h.pump();
      await h.recorder.start();
      await h.c
          .read(routeFollowProvider.notifier)
          .follow(
            FollowedRoute(
              name: 'r',
              destination: 'Tumakuru',
              distanceM: 60000,
              points: [
                for (var i = 0; i <= 600; i++)
                  GeoPoint(12.97 + i * 100 / metresPerDegLat, 77.59),
              ],
            ),
          );
      await t.pump();
      // 5 m/s for 20 minutes; the battery loses 1% every 2 minutes.
      for (var i = 0; i < 600; i++) {
        h.gps.emit(fixAt(h.now, northM: i * 10.0, speedMps: 5));
        if (i % 60 == 0) {
          battery.add((percent: 40 - i ~/ 60, charging: false));
        }
        h.now = h.now.add(const Duration(seconds: 2));
        await t.pump(const Duration(seconds: 2));
      }
      await h.recorder.drained;
      await t.pump(const Duration(minutes: 1));
      final f = h.c.read(rideForecastProvider).forecast!;
      expect(f.remainingM, closeTo(54000, 200));
      expect(f.batteryShort(h.now), isTrue);

      // The battery first; daylight once that is out of the way.
      expect(find.textContaining('Your phone runs out at about km'), findsOne);
      await t.tap(find.text('OK'));
      await settle(t);
      expect(find.textContaining('Sunset is at'), findsOne);
      await t.pump(const Duration(minutes: 3));
      expect(speaker.said, [
        // How fast the battery drains is known only after a while.
        startsWith('You will arrive after dark.'),
        startsWith('Your phone will run out'),
      ]);
      expect(
        alerts.log,
        onScreen
            ? isEmpty
            : [
                'show forecast: You arrive after dark',
                'show forecast: Your phone won\'t last',
              ],
      );

      await t.tap(find.byTooltip('Will I make it?'));
      await settle(t);
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Arrival in Tumakuru'), findsOne);
      expect(t.takeException(), isNull);
      await h.dispose();
    });
  }

  testWidgets('silent when spoken warnings are off', (t) async {
    final speaker = FakeSpeaker();
    final c = ProviderContainer(
      overrides: [
        ridePrefsProvider.overrideWith(
          () => FixedPrefs(const RidePrefs(spokenWarnings: false)),
        ),
        rideAlertsProvider.overrideWithValue(FakeAlerts()),
        speakerProvider.overrideWithValue(speaker),
        appOnScreenProvider.overrideWithValue(() => false),
      ],
    );
    addTearDown(c.dispose);
    c
        .read(rideWarnerProvider)
        .warn(RideAlert.forecast, title: 'a', body: 'b', aloud: 'c');
    expect(speaker.said, isEmpty);
  });
}
