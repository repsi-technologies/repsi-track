import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/core/prefs/ride_prefs.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/road_notes/application/road_notes_providers.dart';
import 'package:repsi_track/features/road_notes/data/road_note_store.dart';
import 'package:repsi_track/features/road_notes/data/supabase_road_notes_api.dart';
import 'package:repsi_track/features/road_notes/domain/note_spotter.dart';
import 'package:repsi_track/features/road_notes/domain/road_note.dart';
import 'package:repsi_track/features/safety/application/ride_warner.dart';
import 'package:repsi_track/features/safety/application/ride_watch.dart';
import 'package:repsi_track/features/voice/application/voice_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../safety/ride_watch_test.dart'
    show FakeAlerts, FakeSpeaker, FixedPrefs;
import '../tracking/live_ride_screen_test.dart' show LiveHarness, settle;
import '../tracking/track_helpers.dart';

GeoPoint north(double m, {double eastM = 0}) =>
    GeoPoint(12.97 + m / metresPerDegLat, 77.59 + eastM / 108350);

RoadNote note(
  String id,
  double northM, {
  double eastM = 0,
  RoadNoteKind kind = RoadNoteKind.dogs,
  bool mine = false,
  RoadNoteChange? change,
}) => RoadNote(
  id: id,
  kind: kind,
  at: north(northM, eastM: eastM),
  notedAt: DateTime.utc(2026, 12, 10),
  expiresAt: DateTime.utc(2027, 2, 1),
  mine: mine,
  change: change,
);

class FakeNotesApi implements RoadNotesApi {
  bool reachable = true;
  final onServer = <String, RoadNote>{};
  final known = <String>{};
  final answers = <(String, bool)>[];
  final lookups = <(List<GeoPoint>, int)>[];

  void _check() {
    if (!reachable) throw TimeoutException('no answer');
  }

  @override
  Future<({Set<String> handled, Set<String> known})> add(
    List<RoadNote> notes,
  ) async {
    _check();
    final ids = {for (final n in notes) n.id};
    for (final n in notes) {
      if (!known.contains(n.id)) onServer[n.id] = n;
    }
    return (handled: ids, known: ids.intersection(known));
  }

  @override
  Future<void> answer(String id, {required bool still}) async {
    _check();
    answers.add((id, still));
  }

  @override
  Future<List<RoadNote>> near(
    List<GeoPoint> line, {
    required int withinM,
  }) async {
    _check();
    lookups.add((line, withinM));
    return onServer.values.toList();
  }
}

void main() {
  group('spotter', () {
    /// Rides north from 0 to [to] in 10 m steps; what was told, and where.
    (List<String>, List<String>) ride(
      NoteSpotter s,
      List<RoadNote> notes,
      int from,
      int to, {
      double eastM = 0,
    }) {
      final told = <String>[], passed = <String>[];
      for (
        var m = from;
        from < to ? m <= to : m >= to;
        m += from < to ? 10 : -10
      ) {
        final r = s.update(north(m.toDouble(), eastM: eastM), notes);
        told.addAll([for (final (n, d) in r.ahead) '${n.id}@${d.round()}']);
        if (r.passed != null) passed.add(r.passed!.id);
      }
      return (told, passed);
    }

    test('tells once, 300 m before, and asks after passing', () {
      final (told, passed) = ride(NoteSpotter(), [note('a', 1000)], 0, 1500);
      expect(told, hasLength(1));
      expect(told.single, matches(r'^a@(29\d|300)$'));
      expect(passed, ['a']);
    });

    test('not for what lies behind or on another road', () {
      final s = NoteSpotter();
      final (told, passed) = ride(
        s,
        [note('behind', -100), note('beside', 500, eastM: 280)],
        0,
        1500,
      );
      expect(told, isEmpty);
      expect(passed, isEmpty);
    });

    test('again on the way back, but asked about only once', () {
      final s = NoteSpotter(), notes = [note('a', 1000)];
      ride(s, notes, 0, 2500);
      final (told, passed) = ride(s, notes, 2500, 0);
      expect(told, hasLength(1));
      expect(passed, isEmpty);
    });

    test('what the rider just noted isn\'t told back', () {
      final s = NoteSpotter()..noted('a');
      final (told, passed) = ride(s, [note('a', 100)], 0, 800);
      expect(told, isEmpty);
      expect(passed, isEmpty);
    });

    test('words', () {
      expect(noteAloud(note('a', 0), 296), 'Dogs in 300 metres.');
      expect(
        noteAloud(note('a', 0, kind: RoadNoteKind.water), 12),
        'Drinking water here.',
      );
    });
  });

  group('store', () {
    late AppDatabase db;
    late RoadNoteStore store;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      store = RoadNoteStore(db);
    });
    tearDown(() => db.close());
    Future<Set<String>> shown() async => {
      for (final n in await store.watch('u1').first) n.id,
    };
    final now = DateTime.utc(2027);

    test('a note the server never saw is just dropped', () async {
      await store.add('u1', note('a', 0, mine: true, change: .add));
      expect(await shown(), {'a'});
      await store.answer('u1', 'a', .remove);
      expect(await shown(), isEmpty);
      expect(await store.changed('u1'), isEmpty);
    });

    test(
      '"gone" hides it at once and is kept until the server knows',
      () async {
        await store.merge('u1', [note('a', 0)], (_) => true, now);
        await store.answer('u1', 'a', .gone);
        expect(await shown(), isEmpty);
        expect((await store.changed('u1')).single.change, RoadNoteChange.gone);
        // A fetch in between doesn't bring it back.
        await store.merge('u1', [note('a', 0)], (_) => true, now);
        expect(await shown(), isEmpty);
        await store.settled('u1', 'a', .gone);
        expect(await store.changed('u1'), isEmpty);
      },
    );

    test('a fetch replaces only its own area, and never the unsent', () async {
      await store.merge(
        'u1',
        [note('near', 0), note('far', 90000)],
        (_) => true,
        now,
      );
      await store.add('u1', note('mine', 10, mine: true, change: .add));
      await store.merge('u1', [note('new', 20)], (p) => p.lat < 13.5, now);
      expect(await shown(), {'far', 'mine', 'new'});
      await db.deleteAllOf('u1');
      expect(await shown(), isEmpty);
    });
  });

  test('an answer from a newer server with an unknown kind is skipped', () {
    final now = DateTime.utc(2027);
    Map<String, dynamic> row(String kind) => {
      'id': 'x',
      'kind': kind,
      'lat': 12.9,
      'lng': 77,
      'days_ago': 3,
      'days_left': 57,
      'mine': false,
    };
    expect(SupabaseRoadNotesApi.parse(row('elephants'), now), isNull);
    final n = SupabaseRoadNotesApi.parse(row('bad_road'), now)!;
    expect(n.kind, RoadNoteKind.badRoad);
    expect(n.expiresAt, DateTime.utc(2027, 2, 27));
  });

  test('distance to a line', () {
    final line = [north(0), north(1000)];
    expect(metresToLine(north(500, eastM: 200), line), closeTo(200, 3));
    expect(metresToLine(north(1300), line), closeTo(300, 3));
  });

  group('on a ride', () {
    late FakeNotesApi api;
    late FakeSpeaker speaker;
    late StreamController<NetworkStatus> net;
    const online = NetworkStatus(
      kind: NetworkKind.wifi,
      internetReachable: true,
    );
    const offline = NetworkStatus(
      kind: NetworkKind.none,
      internetReachable: false,
    );

    LiveHarness boot(WidgetTester t) {
      SharedPreferences.setMockInitialValues({});
      api = FakeNotesApi();
      speaker = FakeSpeaker();
      net = StreamController<NetworkStatus>.broadcast();
      addTearDown(net.close);
      final h = LiveHarness(
        t,
        networks: net.stream,
        overrides: [
          currentUserIdProvider.overrideWithValue('u1'),
          roadNotesApiProvider.overrideWithValue(api),
          ridePrefsProvider.overrideWith(() => FixedPrefs(const RidePrefs())),
          rideAlertsProvider.overrideWithValue(FakeAlerts()),
          speakerProvider.overrideWithValue(speaker),
          appOnScreenProvider.overrideWithValue(() => true),
        ],
      );
      h.c
        ..listen(roadNotesProvider, (_, _) {})
        ..listen(roadNotesKeeperProvider, (_, _) {})
        ..listen(roadNoteWatchProvider, (_, _) {});
      return h;
    }

    Future<void> go(LiveHarness h, int from, int to) async {
      for (var m = from; m <= to; m += 10) {
        h.gps.emit(fixAt(h.now, northM: m.toDouble(), speedMps: 5));
        h.now = h.now.add(const Duration(seconds: 2));
        await h.tester.pump(const Duration(milliseconds: 20));
      }
      await h.recorder.drained;
      await settle(h.tester);
    }

    testWidgets('fetched while online, told offline, asked about after', (
      t,
    ) async {
      final h = boot(t);
      api.onServer['a'] = note('a', 800);
      await h.pump();
      await h.recorder.start();
      net.add(online);
      await go(h, 0, 50);
      expect(api.lookups, hasLength(1));
      // The server learns the place to about a kilometre only.
      expect(api.lookups.single.$1.single.lat, 12.97);
      expect(api.lookups.single.$1.single.lng, 77.59);

      net.add(offline);
      await go(h, 60, 560);
      expect(speaker.said, ['Dogs in 300 metres.']);
      expect(find.textContaining('Dogs, '), findsOne);

      await go(h, 570, 1000);
      expect(find.text('Dogs: still there?'), findsOne);
      await t.tap(find.text('No'));
      await settle(t);
      expect(find.text('Dogs: still there?'), findsNothing);
      expect(h.c.read(roadNotesProvider).value, isEmpty);
      expect(api.answers, isEmpty, reason: 'offline');
      net.add(online);
      await settle(t);
      expect(api.answers, [('a', false)]);
      expect(t.takeException(), isNull);
      await h.dispose();
    });

    testWidgets('marking: not near the start; then two taps, and undo', (
      t,
    ) async {
      final h = boot(t);
      await h.pump();
      await h.recorder.start();
      net.add(offline);
      await go(h, 0, 200);
      final mark = find.byTooltip('Mark something on the road');
      await t.tap(mark);
      await settle(t);
      expect(
        find.textContaining('within 300 m of where you started'),
        findsOne,
      );
      expect(find.text('What is here?'), findsNothing);
      ScaffoldMessenger.of(t.element(mark)).removeCurrentSnackBar();

      await go(h, 210, 500);
      await t.tap(mark);
      await settle(t);
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Broken road'));
      await settle(t);
      await t.pump(const Duration(milliseconds: 400));
      final mine = h.c.read(roadNotesProvider).value!.single;
      expect(mine.kind, RoadNoteKind.badRoad);
      expect(mine.at.lat, closeTo(north(500).lat, 0.0002));
      expect(speaker.said, isEmpty, reason: 'the rider knows');

      net.add(online);
      await settle(t);
      expect(api.onServer.keys, [mine.id]);
      await t.tap(find.text('Undo'));
      await settle(t);
      expect(h.c.read(roadNotesProvider).value, isEmpty);
      expect(api.answers, [(mine.id, false)]);
      expect(t.takeException(), isNull);
      await h.dispose();
    });

    testWidgets('no connection: kept, and sent when it is back', (t) async {
      final h = boot(t);
      await h.pump();
      await h.recorder.start();
      net.add(online);
      await go(h, 0, 400);
      api.reachable = false;
      final notes = h.c.read(roadNotesControllerProvider);
      final adding = notes.add(.dogs, north(400));
      await settle(t);
      expect(api.onServer, isEmpty);
      api.reachable = true;
      // Noted by someone else before: theirs is the one that stays.
      api.known.add((await adding).id);
      net.add(offline);
      await settle(t);
      net.add(online);
      await settle(t);
      await settle(t);
      expect(h.c.read(roadNotesProvider).value, isEmpty);
      await h.dispose();
    });
  });
}
