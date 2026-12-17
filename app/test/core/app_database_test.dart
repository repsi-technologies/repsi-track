import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/utils/ids.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<String> insertRide(RideStatus status) async {
    final id = newId();
    final now = DateTime.now().toUtc();
    await db
        .into(db.localRides)
        .insert(
          LocalRidesCompanion.insert(
            id: id,
            status: status,
            startedAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> insertPoint(
    String rideId, {
    UploadState state = UploadState.pending,
  }) {
    return db
        .into(db.localPoints)
        .insert(
          LocalPointsCompanion.insert(
            id: newId(),
            rideId: rideId,
            recordedAt: DateTime.now().toUtc(),
            lat: 12.97,
            lng: 77.59,
            accuracyM: 5,
            source: 'phone',
            uploadState: Value(state),
          ),
        );
  }

  test('unfinishedRides returns only recording and paused rides', () async {
    final recording = await insertRide(RideStatus.recording);
    final paused = await insertRide(RideStatus.paused);
    await insertRide(RideStatus.finished);
    await insertRide(RideStatus.discarded);

    final ids = (await db.unfinishedRides()).map((r) => r.id).toSet();
    expect(ids, {recording, paused});
  });

  test('pending point count excludes acked points', () async {
    final ride = await insertRide(RideStatus.recording);
    await insertPoint(ride);
    await insertPoint(ride, state: UploadState.inflight);
    await insertPoint(ride, state: UploadState.acked);

    expect(await db.watchPendingPointCount().first, 2);
  });

  test(
    'duplicate point id is rejected (idempotency relies on stable ids)',
    () async {
      final ride = await insertRide(RideStatus.recording);
      final id = newId();
      LocalPointsCompanion point() => LocalPointsCompanion.insert(
        id: id,
        rideId: ride,
        recordedAt: DateTime.now().toUtc(),
        lat: 1,
        lng: 1,
        accuracyM: 5,
        source: 'phone',
      );
      await db.into(db.localPoints).insert(point());
      expect(
        () => db.into(db.localPoints).insert(point()),
        throwsA(isA<SqliteException>()),
      );
    },
  );

  test('newId produces UUIDv7 with a non-decreasing time prefix', () {
    // v7 orders by millisecond only; ids from the same ms may sort either way,
    // which is fine because points are ordered by recordedAt.
    final a = newId();
    final b = newId();
    expect(a[14], '7');
    String msPrefix(String id) => id.replaceAll('-', '').substring(0, 12);
    expect(msPrefix(a).compareTo(msPrefix(b)) <= 0, isTrue);
  });
}
