import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/features/bikes/data/bike_store.dart';
import 'package:repsi_track/features/bikes/domain/bike.dart';
import 'package:repsi_track/features/bikes/domain/bike_service.dart';
import 'package:repsi_track/features/bikes/presentation/bike_art.dart';
import 'package:repsi_track/features/sync/data/sync_queue.dart';
import 'package:repsi_track/features/tracking/data/local_ride_store.dart';

void main() {
  late AppDatabase db;
  late BikeStore store;
  final t0 = DateTime.utc(2026, 12, 22, 6);
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = BikeStore(db);
  });
  tearDown(() => db.close());

  Future<List<LocalBike>> live() => store.watch('u1').first;

  test('the first bike is the default; only one default', () async {
    await store.save(
      'u1',
      const Bike(id: 'a', type: BikeKind.road, brand: ' Giant ', model: 'TCR'),
      t0,
    );
    expect((await live()).single.isDefault, isTrue);
    expect((await live()).single.brand, 'Giant');
    await store.save('u1', const Bike(id: 'b', type: BikeKind.mtb), t0);
    expect(
      [for (final b in await live()) (b.id, b.isDefault)],
      [('a', true), ('b', false)],
    );
    await store.setDefault('u1', 'b', t0);
    expect(
      [for (final b in await live()) (b.id, b.isDefault)],
      [('b', true), ('a', false)],
    );
  });

  test(
    'removing the default hands it on; the row waits for the server',
    () async {
      await store.save('u1', const Bike(id: 'a', type: BikeKind.road), t0);
      await store.save(
        'u1',
        const Bike(id: 'b', type: BikeKind.gravel),
        t0.add(const Duration(minutes: 1)),
      );
      await store.remove('u1', 'a', t0);
      final left = await live();
      expect(left.single.id, 'b');
      expect(left.single.isDefault, isTrue);
      final gone = (await store.dirty('u1')).firstWhere((b) => b.id == 'a');
      expect(gone.deleted, isTrue, reason: 'kept until the server knows');
      await store.markClean('a', gone.updatedAt);
      expect((await store.all('u1')).map((b) => b.id), ['b']);
    },
  );

  test('photos: kept on edit, removed on request, marked for upload', () async {
    final jpg = Uint8List.fromList([1, 2, 3]);
    await store.save(
      'u1',
      const Bike(id: 'a', type: BikeKind.road),
      t0,
      photo: jpg,
    );
    var b = (await live()).single;
    expect(b.photo, jpg);
    expect(b.photoDirty, isTrue);
    await store.markClean('a', b.updatedAt, photoPath: 'u1/a.jpg');
    await store.save('u1', const Bike(id: 'a', type: BikeKind.tt), t0);
    b = (await live()).single;
    expect(b.photo, jpg);
    expect(b.photoPath, 'u1/a.jpg');
    expect(b.photoDirty, isFalse);
    await store.save(
      'u1',
      const Bike(id: 'a', type: BikeKind.tt),
      t0,
      removePhoto: true,
    );
    b = (await live()).single;
    expect(b.photo, isNull);
    expect(b.photoDirty, isTrue);
  });

  test('a change made while uploading stays dirty', () async {
    await store.save('u1', const Bike(id: 'a', type: BikeKind.road), t0);
    final sent = (await live()).single.updatedAt;
    await store.save(
      'u1',
      const Bike(id: 'a', type: BikeKind.road, nickname: 'Red'),
      t0.add(const Duration(seconds: 5)),
    );
    await store.markClean('a', sent);
    expect((await live()).single.dirty, isTrue);
  });

  test('server bikes merge in; local unsent changes win', () async {
    await store.save(
      'u1',
      const Bike(id: 'a', type: BikeKind.road, nickname: 'mine'),
      t0,
    );
    await store.merge('u1', [
      RemoteBike(
        id: 'a',
        type: 'mtb',
        brand: '',
        model: '',
        nickname: 'server',
        isDefault: true,
        createdAt: t0,
        updatedAt: t0,
      ),
      RemoteBike(
        id: 'z',
        type: 'folding',
        brand: 'Brompton',
        model: 'C Line',
        nickname: '',
        isDefault: false,
        createdAt: t0,
        updatedAt: t0,
      ),
    ]);
    final bikes = {for (final b in await live()) b.id: b};
    expect(bikes['a']!.nickname, 'mine');
    expect(bikes['z']!.brand, 'Brompton');
    expect(bikes['z']!.dirty, isFalse);
    // Removed on another phone: gone here too.
    await store.merge('u1', const []);
    expect((await live()).map((b) => b.id), ['a']);
  });

  test('rides record the bike, and go up again once the bike is up', () async {
    final rides = LocalRideStore(db);
    await rides.createRide(id: 'r1', startedAt: t0, userId: 'u1', bikeId: 'a');
    final row = await (db.select(db.localRides)).getSingle();
    expect(row.bikeId, 'a');
    expect(SyncQueue.ridePayload(row)['bike_id'], 'a');
    await (db.update(db.localRides))
        .write(const LocalRidesCompanion(syncState: Value(SyncState.synced)));
    await store.requeueRidesOf('a');
    expect(
      (await (db.select(db.localRides)).getSingle()).syncState,
      SyncState.pending,
    );
  });

  test('km per bike leaves out rides without one', () {
    expect(metresPerBike([('a', 1000), (null, 500), ('a', 250), ('b', 10)]), {
      'a': 1250,
      'b': 10,
    });
  });

  test('names: nickname, else make and model, else the type', () {
    expect(const Bike(id: '', type: BikeKind.road).name, 'Road bike');
    const b = Bike(id: '', type: BikeKind.road, brand: 'Trek', model: 'Domane');
    expect(b.name, 'Trek Domane');
    const n = Bike(
      id: '',
      type: BikeKind.road,
      brand: 'Trek',
      model: 'Domane',
      nickname: 'Rocket',
    );
    expect(n.name, 'Rocket');
    expect(n.detail, 'Trek Domane · Road bike');
  });

  testWidgets('every kind has a drawing that paints', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Wrap(
            children: [
              for (final k in BikeKind.values) BikeArt(kind: k, width: 80),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(BikeArt), findsNWidgets(BikeKind.values.length));
    expect(tester.takeException(), isNull);
  });

  test('a v5 database gets the garage and keeps its rides', () async {
    final old = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute('''
            CREATE TABLE local_rides (
              id TEXT NOT NULL, user_id TEXT NULL, status TEXT NOT NULL,
              started_at INTEGER NOT NULL, ended_at INTEGER NULL,
              summary_json TEXT NULL,
              pauses_json TEXT NOT NULL DEFAULT '[]',
              attempt TEXT NULL, title TEXT NULL,
              discovery_enabled INTEGER NOT NULL DEFAULT 0,
              sync_state TEXT NOT NULL DEFAULT 'pending',
              updated_at INTEGER NOT NULL, PRIMARY KEY (id));
          ''');
          raw.execute(
            "INSERT INTO local_rides (id, status, started_at, updated_at, title) "
            "VALUES ('old', 'finished', 1700000000, 1700000000, 'Named')",
          );
          raw.execute(
            'CREATE TABLE local_shares (id TEXT NOT NULL PRIMARY KEY, '
            'user_id TEXT NOT NULL, token TEXT NOT NULL, ride_id TEXT, '
            'length TEXT NOT NULL, show_name INTEGER NOT NULL, '
            'show_numbers INTEGER NOT NULL, show_route INTEGER NOT NULL, '
            'created_at INTEGER NOT NULL, expires_at INTEGER NOT NULL, '
            'synced INTEGER NOT NULL DEFAULT 0, '
            'stopped INTEGER NOT NULL DEFAULT 0)',
          );
          raw.execute('PRAGMA user_version = 5');
        },
      ),
    );
    addTearDown(old.close);
    final r = await old.select(old.localRides).getSingle();
    expect(r.title, 'Named');
    expect(r.bikeId, isNull);
    expect(await old.select(old.localBikes).get(), isEmpty);
  });

  group('service reminders', () {
    RemoteBike server({String? service, bool takes = true}) => RemoteBike(
      id: 'a',
      type: 'road',
      brand: '',
      model: '',
      nickname: 'server',
      isDefault: true,
      createdAt: t0,
      updatedAt: t0,
      serviceJson: service,
      takesService: takes,
    );
    final plan = const ServicePlan().change(
      ServiceKind.lube,
      ServiceRule(everyKm: 300, doneAt: t0),
    );

    test('count the km since each job was done', () {
      final s = {
        for (final x in serviceStatus(plan, [
          (t0.subtract(const Duration(days: 1)), 900000.0),
          (t0.add(const Duration(days: 1)), 299000.0),
        ]))
          x.kind: x,
      };
      expect(s[ServiceKind.lube]!.sinceM, 299000);
      expect(s[ServiceKind.lube]!.due, isFalse);
      expect(s[ServiceKind.brakes]!.sinceM, 1199000);
      expect(s[ServiceKind.brakes]!.due, isTrue);
      final off = serviceStatus(
        plan.change(
          ServiceKind.brakes,
          const ServiceRule(everyKm: 1000, on: false),
        ),
        [(t0, 5000000.0)],
      );
      expect(off.firstWhere((x) => x.kind == ServiceKind.brakes).due, isFalse);
    });

    test('kept as JSON; odd data falls back to the usual ones', () {
      final back = ServicePlan.parse(plan.toJson());
      expect(back[ServiceKind.lube].everyKm, 300);
      expect(back[ServiceKind.lube].doneAt, t0);
      expect(back[ServiceKind.tyres].everyKm, 4000);
      for (final odd in ['', '[]', '{"lube": 3}', '{"lube": {"on": "x"}}']) {
        expect(ServicePlan.parse(odd)[ServiceKind.lube].everyKm, 250);
      }
    });

    test('editing the bike keeps them, and they wait for upload', () async {
      await store.save('u1', const Bike(id: 'a', type: BikeKind.road), t0);
      await store.markClean('a', t0);
      await store.saveService('a', plan, t0.add(const Duration(seconds: 1)));
      expect((await live()).single.dirty, isTrue);
      await store.save(
        'u1',
        const Bike(id: 'a', type: BikeKind.road, nickname: 'Red'),
        t0.add(const Duration(seconds: 2)),
      );
      final b = bikeFromLocal((await live()).single);
      expect(b.nickname, 'Red');
      expect(b.service[ServiceKind.lube].everyKm, 300);
    });

    test(
      'a server without them never wipes them; a new one gets them',
      () async {
        await store.save('u1', const Bike(id: 'a', type: BikeKind.road), t0);
        await store.saveService('a', plan, t0);
        await store.markClean('a', (await live()).single.updatedAt);
        expect((await live()).single.dirty, isFalse);
        await store.merge('u1', [server(takes: false)]);
        var b = (await live()).single;
        expect(b.nickname, 'server');
        expect(b.serviceJson, plan.toJson());
        expect(b.dirty, isFalse);
        await store.merge('u1', [server()]);
        b = (await live()).single;
        expect(b.serviceJson, plan.toJson());
        expect(b.dirty, isTrue, reason: 'sent now that the server takes them');
        await store.markClean('a', b.updatedAt);
        await store.merge('u1', [server(service: '{"lube":{"every_km":200}}')]);
        b = (await live()).single;
        expect(bikeFromLocal(b).service[ServiceKind.lube].everyKm, 200);
        expect(b.dirty, isFalse);
      },
    );
  });
}
