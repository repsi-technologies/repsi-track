import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/core/prefs/ride_prefs.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/features/routes/application/route_follow.dart';
import 'package:repsi_track/features/routes/domain/route_follower.dart';
import 'package:repsi_track/features/safety/application/contacts_providers.dart';
import 'package:repsi_track/features/safety/application/ride_watch.dart';
import 'package:repsi_track/features/safety/application/sos_controller.dart';
import 'package:repsi_track/features/safety/data/impact_sensor.dart';
import 'package:repsi_track/features/safety/data/ride_alerts.dart';
import 'package:repsi_track/features/safety/domain/emergency_contact.dart';
import 'package:repsi_track/features/safety/presentation/crash_guard.dart';
import 'package:repsi_track/features/safety/presentation/sos_panel.dart';
import 'package:repsi_track/features/voice/application/voice_providers.dart';
import 'package:repsi_track/features/voice/data/tts_speaker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tracking/live_ride_screen_test.dart' show LiveHarness, settle;
import '../tracking/track_helpers.dart';

class FakeAlerts implements RideAlerts {
  final log = <String>[];
  @override
  Future<void> prepare() async {}
  @override
  Future<void> show(RideAlert alert, String title, String body) async =>
      log.add('show ${alert.name}: $title');
  @override
  Future<void> cancel(RideAlert alert) async => log.add('cancel ${alert.name}');
}

class FakeSpeaker implements Speaker {
  final said = <String>[];
  int stopped = 0;
  @override
  Future<void> say(String text, {bool urgent = false}) async => said.add(text);
  @override
  Future<void> stop() async => stopped++;
}

class FakeImpacts implements ImpactSensor {
  final ctrl = StreamController<double>.broadcast(sync: true);
  @override
  Stream<double> start() => ctrl.stream;
}

class FixedPrefs extends RidePrefsNotifier {
  FixedPrefs(this.value);
  final RidePrefs value;
  @override
  RidePrefs build() => value;
}

class FakeContacts extends ContactsNotifier {
  FakeContacts(this.people);
  final List<EmergencyContact> people;
  @override
  Future<List<EmergencyContact>> build() async => people;
}

class World {
  World(WidgetTester t, RidePrefs prefs, {List<EmergencyContact>? contacts}) {
    SharedPreferences.setMockInitialValues({});
    h = LiveHarness(
      t,
      overrides: <Override>[
        ridePrefsProvider.overrideWith(() => FixedPrefs(prefs)),
        rideAlertsProvider.overrideWithValue(alerts),
        speakerProvider.overrideWithValue(speaker),
        impactSensorProvider.overrideWithValue(impacts),
        crashCheckSupportedProvider.overrideWithValue(true),
        openOutsideProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
        contactsProvider.overrideWith(() => FakeContacts(contacts ?? const [])),
      ],
    );
    h.c
      ..listen(voiceUpdatesProvider, (_, _) {})
      ..listen(rideWatchProvider, (_, _) {})
      ..listen(routeFollowProvider, (_, _) {});
  }
  late final LiveHarness h;
  final alerts = FakeAlerts();
  final speaker = FakeSpeaker();
  final impacts = FakeImpacts();
  final opened = <Uri>[];

  RideWatchState get watch => h.c.read(rideWatchProvider);

  /// Time passes; the phone reports the same place every 5 s.
  Future<void> stand(Duration d, {double northM = 0}) async {
    for (var s = 0; s < d.inSeconds; s += 5) {
      h.now = h.now.add(const Duration(seconds: 5));
      h.gps.emit(fixAt(h.now, northM: northM, speedMps: 0));
      await h.tester.pump(const Duration(seconds: 5));
    }
  }
}

const mum = EmergencyContact(id: '1', name: 'Mum', phoneE164: '+919876543210');

void main() {
  testWidgets('a long stop is asked about once, and goes with riding on', (
    t,
  ) async {
    final w = World(t, const RidePrefs(longStopMin: 10));
    await w.h.pump();
    await w.h.recorder.start();
    await w.h.ride(11);
    await w.stand(const Duration(minutes: 9), northM: 100);
    expect(w.alerts.log, isEmpty);
    await w.stand(const Duration(minutes: 2), northM: 100);
    expect(w.alerts.log, ['show longStop: All OK?']);
    expect(find.textContaining('All OK? You stopped at'), findsOneWidget);

    await t.tap(find.text('I\'m OK'));
    await t.pump();
    expect(find.textContaining('All OK?'), findsNothing);
    await w.stand(const Duration(minutes: 15), northM: 100);
    expect(w.alerts.log, ['show longStop: All OK?', 'cancel longStop']);
    expect(t.takeException(), isNull);
    await w.h.dispose();
  });

  testWidgets('no question when switched off', (t) async {
    final w = World(t, const RidePrefs(longStopMin: null));
    await w.h.pump();
    await w.h.recorder.start();
    await w.h.ride(11);
    await w.stand(const Duration(minutes: 40), northM: 100);
    expect(w.alerts.log, isEmpty);
    await w.h.dispose();
  });

  testWidgets('crash: asks, then calls for help out loud, until answered', (
    t,
  ) async {
    final w = World(t, const RidePrefs(crashCheck: true));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: w.h.c,
        child: MaterialApp(
          theme: AppTheme.dark(),
          builder: (_, child) => CrashGuard(child: child!),
          home: const Scaffold(body: Text('any screen')),
        ),
      ),
    );
    await w.h.recorder.start();
    await w.h.ride(20);
    w.impacts.ctrl.add(95);
    await w.stand(const Duration(seconds: 45), northM: 190);
    expect(w.watch.crash, isTrue);
    expect(find.text('ARE YOU OK?'), findsOneWidget);
    expect(w.alerts.log, ['show crash: Are you OK?']);
    expect(w.speaker.said.first, startsWith('Are you OK?'));

    await w.stand(const Duration(seconds: 40), northM: 190);
    expect(find.text('HELP NEEDED'), findsOneWidget);
    expect(w.speaker.said.last, contains('Please call 1 1 2'));
    // It never calls or messages by itself.
    expect(w.opened, isEmpty);
    expect(t.takeException(), isNull);

    await t.tap(find.text('I\'M OK'));
    await t.pump();
    expect(w.watch.crash, isFalse);
    expect(find.text('any screen'), findsOneWidget);
    expect(w.speaker.stopped, 1);
    expect(w.alerts.log.last, 'cancel crash');
    await w.h.dispose();
  });

  testWidgets('a knock and riding on is no crash; nor with the check off', (
    t,
  ) async {
    for (final on in [true, false]) {
      final w = World(t, RidePrefs(crashCheck: on));
      await w.h.pump();
      await w.h.recorder.start();
      await w.h.ride(20);
      expect(w.impacts.ctrl.hasListener, on);
      w.impacts.ctrl.add(95);
      if (on) {
        for (var i = 20; i < 50; i++) {
          w.h.gps.emit(fixAt(w.h.now, northM: i * 10.0, speedMps: 5));
          w.h.now = w.h.now.add(const Duration(seconds: 2));
          await t.pump(const Duration(seconds: 2));
        }
      } else {
        await w.stand(const Duration(minutes: 2), northM: 190);
      }
      expect(w.watch.crash, isFalse, reason: 'check on: $on');
      await w.h.dispose();
    }
  });

  testWidgets('spoken updates: at each mark, once, with km to go', (t) async {
    final w = World(t, const RidePrefs(voiceEveryKm: 1));
    await w.h.pump();
    await w.h.recorder.start();
    await w.h.c
        .read(routeFollowProvider.notifier)
        .follow(
          FollowedRoute(
            name: 'r',
            destination: 'Hosur',
            distanceM: 5000,
            points: [
              for (var i = 0; i <= 50; i++)
                GeoPoint(12.97 + i * 100 / metresPerDegLat, 77.59),
            ],
          ),
        );
    await w.h.ride(98);
    expect(w.speaker.said, isEmpty);
    await t.pump();
    expect(find.textContaining('km to go'), findsOneWidget);
    for (var i = 98; i < 110; i++) {
      w.h.gps.emit(fixAt(w.h.now, northM: i * 10.0, speedMps: 5));
      w.h.now = w.h.now.add(const Duration(seconds: 2));
    }
    await t.pump();
    await w.h.recorder.drained;
    await t.pump();
    expect(w.speaker.said, hasLength(1));
    expect(
      w.speaker.said.single,
      startsWith('1 kilometre. 3 minutes. Average'),
    );
    expect(w.speaker.said.single, endsWith('4 kilometres to go.'));

    // Off the route: said once, shown in the bar.
    for (var i = 0; i < 20; i++) {
      final f = fixAt(w.h.now, northM: 1100, speedMps: 5);
      w.h.gps.emit(f.copyEast((i + 1) * 10.0));
      await t.pump();
      await w.h.recorder.drained;
      w.h.now = w.h.now.add(const Duration(seconds: 2));
    }
    await t.pump();
    await w.h.recorder.drained;
    await t.pump();
    expect(find.text('Off the route'), findsOneWidget);
    expect(w.speaker.said.last, 'You are off the route.');
    expect(t.takeException(), isNull);

    await t.tap(find.byTooltip('Stop following the route'));
    await settle(t);
    expect(find.text('Off the route'), findsNothing);
    await w.h.dispose();
  });

  group('SOS panel', () {
    Future<World> open(WidgetTester t, List<EmergencyContact> people) async {
      final w = World(t, const RidePrefs(), contacts: people);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: w.h.c,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const Scaffold(
              body: SingleChildScrollView(child: SosPanel()),
            ),
          ),
        ),
      );
      await t.pump();
      return w;
    }

    testWidgets('writes to the contacts with the place of the ride', (t) async {
      final w = await open(t, const [mum]);
      await w.h.recorder.start();
      await w.h.ride(5);
      expect(find.textContaining('To: Mum.'), findsOneWidget);
      final hold = await t.startGesture(t.getCenter(find.text('SOS')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 2100));
      await hold.up();
      await settle(t);
      expect(w.opened.single.scheme, 'sms');
      expect(w.opened.single.path, '+919876543210');
      expect(
        w.opened.single.queryParameters['body'],
        contains('https://maps.google.com/?q=12.97036,77.59000'),
      );
      expect(find.textContaining('Press send'), findsOneWidget);
      await w.h.dispose();
    });

    testWidgets('a short press does nothing', (t) async {
      final w = await open(t, const [mum]);
      await t.tap(find.text('SOS'));
      await t.pump(const Duration(seconds: 3));
      expect(w.opened, isEmpty);
      await w.h.dispose();
    });

    testWidgets('without contacts it dials 112', (t) async {
      final w = await open(t, const []);
      final hold = await t.startGesture(t.getCenter(find.text('SOS')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 2100));
      await hold.up();
      await settle(t);
      expect(w.opened.single.toString(), 'tel:112');
      await w.h.dispose();
    });
  });

  test('ride settings are kept, and old ones still load', () {
    const p = RidePrefs(voiceEveryKm: 5, longStopMin: null, crashCheck: true);
    final back = RidePrefs.fromJson(p.toJson());
    expect(back.voiceEveryKm, 5);
    expect(back.longStopMin, isNull);
    expect(back.crashCheck, isTrue);
    final old = RidePrefs.fromJson({'auto_pause': false});
    expect(old.autoPause, isFalse);
    expect(old.voiceEveryKm, isNull);
    expect(old.longStopMin, 20);
    expect(old.crashCheck, isFalse);
  });
}
