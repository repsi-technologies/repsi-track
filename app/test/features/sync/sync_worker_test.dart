import 'dart:async';
import 'dart:math';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/sync/application/sync_controller.dart';
import 'package:repsi_track/features/sync/application/sync_worker.dart';
import 'package:repsi_track/features/sync/data/sync_queue.dart';
import 'package:repsi_track/features/sync/domain/sync_models.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';
import 'package:repsi_track/features/tracking/data/local_ride_store.dart';
import 'package:repsi_track/features/tracking/domain/location_sample.dart';

import '../tracking/track_helpers.dart';

/// Behaves like sync_ride: idempotent by point id, rejects impossible
/// coordinates, remembers ride rows.
class FakeServer implements RideSyncApi {
  final rides = <String, Map<String, Object?>>{};
  final points = <String, Map<String, Object?>>{};
  final calls = <(Map<String, Object?>, List<Map<String, Object?>>)>[];
  Object? failWith;
  bool dropAcks = false;

  /// Runs while a request is "in flight", before the answer.
  Future<void> Function()? during;

  @override
  Future<SyncAck> upload(
    Map<String, Object?> ride,
    List<Map<String, Object?>> pts,
  ) async {
    calls.add((ride, pts));
    if (during != null) await during!();
    if (failWith != null) throw failWith!;
    rides[ride['id']! as String] = ride;
    final acked = <String>{};
    final rejected = <String>{};
    for (final p in pts) {
      final id = p['id']! as String;
      if ((p['lat']! as double).abs() > 90) {
        rejected.add(id);
      } else {
        points[id] = p;
        acked.add(id);
      }
    }
    return dropAcks
        ? const SyncAck()
        : SyncAck(acked: acked, rejected: rejected);
  }
}

late AppDatabase db;
late LocalRideStore store;
late SyncQueue queue;
late FakeServer server;
var clock = DateTime.utc(2026, 12, 18, 6);

Future<String> seedRide({
  String id = 'r1',
  String? userId = 'u1',
  int points = 0,
  DateTime? start,
  RideStatus status = RideStatus.recording,
}) async {
  final t0 = start ?? clock;
  await store.createRide(id: id, startedAt: t0, userId: userId);
  for (var i = 0; i < points; i++) {
    await store.insertPoint(
      id,
      fixAt(t0.add(Duration(seconds: i * 2)), northM: i * 10.0),
    );
  }
  if (status != RideStatus.recording) {
    await (db.update(db.localRides)..where((r) => r.id.equals(id))).write(
      LocalRidesCompanion(status: Value(status), endedAt: Value(clock)),
    );
  }
  return id;
}

Future<Map<UploadState, int>> states() async {
  final rows = await db.select(db.localPoints).get();
  return {
    for (final s in UploadState.values)
      s: rows.where((r) => r.uploadState == s).length,
  };
}

SyncWorker worker({int batch = 500}) =>
    SyncWorker(queue: queue, api: server, now: () => clock, batchSize: batch);

void main() {
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = LocalRideStore(db);
    queue = SyncQueue(db);
    server = FakeServer();
  });
  tearDown(() => db.close());

  group('SyncWorker', () {
    test(
      'uploads all pending points in batches, then has nothing to do',
      () async {
        await seedRide(points: 12);
        final run = await worker(batch: 5).run('u1');

        expect(run.requests, 3); // 5 + 5 + 2
        expect(run.points, 12);
        expect(server.points, hasLength(12));
        expect(await states(), {
          UploadState.pending: 0,
          UploadState.inflight: 0,
          UploadState.acked: 12,
        });
        // Oldest first within the ride.
        final firstBatch = server.calls.first.$2;
        expect(firstBatch.first['t'], clock.toIso8601String());
        expect(server.rides['r1']!['status'], 'recording');

        final again = await worker().run('u1');
        expect(again.requests, 0, reason: 'ride synced, points acked');
      },
    );

    test('while people watch, a point recorded during the upload waits for the '
        'next pass, so passes stay under the server limit', () async {
      await seedRide(points: 3);
      var n = 3;
      server.during = () async {
        await store.insertPoint(
          'r1',
          fixAt(clock.add(Duration(seconds: n * 2)), northM: n++ * 10.0),
        );
      };
      expect((await worker().run('u1', live: true)).requests, 1);
      expect(server.points, hasLength(3));
      expect((await worker().run('u1', live: true)).requests, 1);
      expect(server.points, hasLength(4));
    });

    test('while people watch, a long backlog still goes up in one pass, and so '
        'does a ride that ends meanwhile', () async {
      await seedRide(points: 12);
      expect((await worker(batch: 5).run('u1', live: true)).points, 12);

      await store.insertPoint(
        'r1',
        fixAt(clock.add(const Duration(minutes: 1)), northM: 300),
      );
      server.during = () async {
        server.during = null;
        final later = clock.add(const Duration(minutes: 1));
        await store.setState('r1', RideStatus.paused, const [], later);
      };
      await worker().run('u1', live: true);
      expect(server.rides['r1']!['status'], 'paused');
    });

    test(
      'a failed request puts the batch back and counts the attempt',
      () async {
        await seedRide(points: 3);
        server.failWith = TimeoutException('slow');
        await expectLater(worker().run('u1'), throwsA(isA<TimeoutException>()));

        final rows = await db.select(db.localPoints).get();
        expect(rows.every((r) => r.uploadState == UploadState.pending), isTrue);
        expect(rows.every((r) => r.attemptCount == 1), isTrue);
        expect(rows.every((r) => r.inflightSince == null), isTrue);

        server.failWith = null;
        await worker().run('u1');
        expect(server.points, hasLength(3), reason: 'retry sends them again');
      },
    );

    test(
      'retry after a lost response does not duplicate on the server',
      () async {
        await seedRide(points: 4);
        // Server stores the points but the answer never arrives.
        server.during = () async {
          server.during = null;
          final call = server.calls.last;
          await server.upload(call.$1, call.$2);
          server.calls.removeLast();
          throw const SocketExceptionStub();
        };
        await expectLater(
          worker().run('u1'),
          throwsA(isA<SocketExceptionStub>()),
        );
        expect(server.points, hasLength(4));
        await worker().run('u1');
        expect(server.points, hasLength(4));
        expect((await states())[UploadState.acked], 4);
      },
    );

    test('rejected points leave the queue; unanswered ones back off', () async {
      await seedRide(points: 2);
      await store.insertPoint(
        'r1',
        LocationSample(
          lat: 123,
          lng: 77,
          accuracyM: 5,
          timestampUtc: clock,
          source: LocationSource.phone,
        ),
      );
      await worker().run('u1');
      expect(server.points, hasLength(2));
      expect((await states())[UploadState.acked], 3);

      await seedRide(
        id: 'r2',
        points: 2,
        start: clock.add(const Duration(hours: 1)),
      );
      server.dropAcks = true;
      await expectLater(
        worker().run('u1'),
        throwsA(isA<SyncProtocolException>()),
      );
      expect((await states())[UploadState.pending], 2);
    });

    test('a discarded ride is reported once, then deleted locally', () async {
      await seedRide(points: 5, status: RideStatus.discarded);
      final run = await worker().run('u1');
      expect(run.requests, 1);
      expect(server.calls.single.$1['status'], 'discarded');
      expect(server.calls.single.$2, isEmpty, reason: 'track not sent');
      expect(await db.select(db.localRides).get(), isEmpty);
      expect(await db.select(db.localPoints).get(), isEmpty);
    });

    test(
      "only the signed-in rider's rides upload; unowned ones are claimed",
      () async {
        await seedRide(id: 'mine', points: 2);
        await seedRide(
          id: 'other',
          userId: 'u2',
          points: 2,
          start: clock.add(const Duration(minutes: 5)),
        );
        await seedRide(
          id: 'legacy',
          userId: null,
          points: 1,
          start: clock.add(const Duration(minutes: 10)),
        );
        await worker().run('u1');
        expect(server.rides.keys, unorderedEquals(['mine', 'legacy']));
        final other = await (db.select(
          db.localPoints,
        )..where((p) => p.rideId.equals('other'))).get();
        expect(
          other.every((p) => p.uploadState == UploadState.pending),
          isTrue,
        );
        final legacy = await (db.select(
          db.localRides,
        )..where((r) => r.id.equals('legacy'))).getSingle();
        expect(legacy.userId, 'u1');
      },
    );

    test('points stuck inflight after a crash are sent again', () async {
      await seedRide(points: 3);
      await queue.takeBatch('r1', clock.subtract(const Duration(minutes: 5)));
      expect((await states())[UploadState.inflight], 3);
      await worker().run('u1');
      expect((await states())[UploadState.acked], 3);
    });

    test(
      'a ride finished while its upload was in flight is sent again',
      () async {
        await seedRide(points: 2);
        server.during = () async {
          server.during = null;
          clock = clock.add(const Duration(minutes: 1));
          await store.setState('r1', RideStatus.paused, const [], clock);
        };
        await worker().run('u1');
        expect(server.calls, hasLength(2));
        expect(server.rides['r1']!['status'], 'paused');
        final ride = await db.select(db.localRides).getSingle();
        expect(ride.syncState, SyncState.synced);
      },
    );
  });

  group('SyncController', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    late StreamController<NetworkStatus> net;
    late ProviderContainer c;
    String? user = 'u1';

    const online = NetworkStatus(
      kind: NetworkKind.wifi,
      internetReachable: true,
    );
    const offline = NetworkStatus(
      kind: NetworkKind.none,
      internetReachable: false,
    );

    ProviderContainer boot() {
      net = StreamController<NetworkStatus>.broadcast();
      addTearDown(net.close);
      c = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          supabaseClientProvider.overrideWithValue(null),
          rideSyncApiProvider.overrideWithValue(server),
          currentUserIdProvider.overrideWith((ref) => user),
          clockProvider.overrideWithValue(() => clock),
          networkStatusProvider.overrideWith((ref) => net.stream),
          syncRandomProvider.overrideWithValue(Random(1)),
          locationProviderProvider.overrideWithValue(FakeGps()),
        ],
      );
      addTearDown(c.dispose);
      c.listen(syncControllerProvider, (_, _) {});
      return c;
    }

    SyncController ctl() => c.read(syncControllerProvider.notifier);
    SyncStatus status() => c.read(syncControllerProvider);

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      await ctl().syncNow();
    }

    setUp(() => user = 'u1');

    test('backoff doubles from 2 s and caps at 5 minutes with jitter', () {
      final r = Random(7);
      final d1 = SyncController.backoff(1, r);
      expect(d1.inMilliseconds, inInclusiveRange(2000, 2400));
      expect(SyncController.backoff(3, r).inSeconds, inInclusiveRange(8, 9));
      final capped = SyncController.backoff(20, r);
      expect(capped.inSeconds, inInclusiveRange(300, 360));
    });

    test('offline: waits; network back: uploads right away', () async {
      await seedRide(points: 3);
      boot();
      net.add(offline);
      await settle();
      expect(status().phase, SyncPhase.offline);
      expect(server.calls, isEmpty);

      net.add(online);
      await settle();
      expect(server.points, hasLength(3));
      expect(status().phase, SyncPhase.idle);
      expect(status().lastSyncAt, clock);
    });

    test('failure backs off; a forced retry ignores the wait', () async {
      await seedRide(points: 2);
      server.failWith = const SocketExceptionStub();
      boot();
      net.add(online);
      await settle();
      expect(status().phase, SyncPhase.retrying);
      expect(status().failures, 1);
      expect(status().nextRetryAt!.isAfter(clock), isTrue);
      expect(status().lastError, isNotNull);

      final calls = server.calls.length;
      await ctl().syncNow();
      expect(server.calls.length, calls, reason: 'still inside backoff');

      server.failWith = null;
      await ctl().syncNow(force: true);
      expect(status().phase, SyncPhase.idle);
      expect(status().failures, 0);
      expect(server.points, hasLength(2));
    });

    test('signed out: nothing uploads', () async {
      user = null;
      await seedRide(points: 2);
      boot();
      net.add(online);
      await settle();
      expect(status().phase, SyncPhase.signedOut);
      expect(server.calls, isEmpty);
    });

    test('finishing a ride uploads it with its summary', () async {
      boot();
      net.add(online);
      await settle();
      final gps = c.read(locationProviderProvider) as FakeGps;
      final rec = c.read(rideRecorderProvider.notifier);
      await rec.start();
      for (var i = 0; i < 6; i++) {
        gps.emit(fixAt(clock, northM: i * 10.0, speedMps: 5));
        clock = clock.add(const Duration(seconds: 2));
      }
      await Future<void>.delayed(Duration.zero);
      await rec.drained;
      await rec.finish();
      await settle();

      final ride = server.rides.values.single;
      expect(ride['status'], 'finished');
      expect((ride['summary']! as Map)['distance_m'], closeTo(50, 1));
      expect(server.points, hasLength(6));
      expect((await states())[UploadState.pending], 0);
    });
  });
}

class SocketExceptionStub implements Exception {
  const SocketExceptionStub();
}
