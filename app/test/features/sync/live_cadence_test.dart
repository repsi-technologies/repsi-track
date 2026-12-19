import 'dart:async';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/sync/application/sync_controller.dart';
import 'package:repsi_track/features/sync/domain/sync_models.dart';
import 'package:repsi_track/features/tracking/application/ride_recorder.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';

import '../tracking/track_helpers.dart';

/// A server that says whether anyone in the rider's groups is watching.
class _Server implements RideSyncApi {
  bool? followed;
  final statuses = <Object?>[];

  @override
  Future<SyncAck> upload(
    Map<String, Object?> ride,
    List<Map<String, Object?>> points,
  ) async {
    statuses.add(ride['status']);
    return SyncAck(
      acked: {for (final p in points) p['id']! as String},
      followed: followed,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late _Server server;
  late ProviderContainer c;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    server = _Server();
    c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        supabaseClientProvider.overrideWithValue(null),
        rideSyncApiProvider.overrideWithValue(server),
        currentUserIdProvider.overrideWithValue('u1'),
        networkStatusProvider.overrideWith(
          (ref) => Stream.value(
            const NetworkStatus(
              kind: NetworkKind.wifi,
              internetReachable: true,
            ),
          ),
        ),
        syncRandomProvider.overrideWithValue(Random(1)),
        locationProviderProvider.overrideWithValue(FakeGps()),
        riderWeightProvider.overrideWithValue(null),
      ],
    );
    c.listen(syncControllerProvider, (_, _) {});
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  SyncController sync() => c.read(syncControllerProvider.notifier);
  RideRecorder recorder() => c.read(rideRecorderProvider.notifier);

  Future<void> upload() async {
    // Joins a pass that is running, then makes one that sees the ride.
    await sync().syncNow(force: true);
    final id = c.read(rideRecorderProvider).rideId;
    if (id != null) {
      await (db.update(db.localRides)..where((r) => r.id.equals(id))).write(
        LocalRidesCompanion.custom(updatedAt: db.localRides.updatedAt),
      );
    }
    await sync().syncNow(force: true, live: true);
  }

  Future<void> until(bool Function() done, String what) async {
    for (var i = 0; i < 200; i++) {
      if (done()) return;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('never happened: $what');
  }

  test('a ride nobody can see goes up every 30 s', () async {
    await recorder().start();
    await upload();
    expect(server.statuses, isNotEmpty);
    expect(sync().uploadsLive, isFalse);
  });

  test('a group member alone on the road goes up every 30 s', () async {
    server.followed = false;
    await recorder().start();
    await upload();
    expect(sync().uploadsLive, isFalse);
  });

  test('someone in the group watches: points go up every 4 s, and the rest '
      'of the group hears about a pause at once', () async {
    server.followed = true;
    await recorder().start();
    await upload();
    await until(() => sync().uploadsLive, 'quick uploads');

    await recorder().pause();
    expect(sync().uploadsLive, isFalse, reason: 'a paused ride is quiet');
    await until(() => server.statuses.last == 'paused', 'pause uploaded');

    await recorder().resume();
    await until(() => sync().uploadsLive, 'quick uploads again');

    await recorder().discard();
    expect(sync().uploadsLive, isFalse);
  });

  test('a live link and a group together still use one timer', () async {
    server.followed = true;
    await recorder().start();
    sync().setShared(true);
    await upload();
    await until(() => sync().uploadsLive, 'quick uploads');

    sync().setShared(false);
    expect(sync().uploadsLive, isTrue, reason: 'the group still watches');
  });
}
