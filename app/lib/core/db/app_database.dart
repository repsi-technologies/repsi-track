import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/sharing/domain/live_share.dart' show ShareLength;
import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [LocalRides, LocalPoints, LocalShares, Outbox])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefault());

  static QueryExecutor _openDefault() => driftDatabase(name: 'repsi_track');

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(localRides, localRides.pausesJson);
        await m.addColumn(localRides, localRides.userId);
      }
      if (from < 3) await m.createTable(localShares);
    },
    beforeOpen: (details) async {
      // WAL keeps point writes cheap while the sync worker reads.
      await customStatement('PRAGMA journal_mode=WAL');
      await customStatement('PRAGMA foreign_keys=ON');
    },
  );

  /// Rides of [userId] (plus unclaimed ones) left in recording/paused
  /// state, e.g. after the app was killed. Null [userId] = all rides.
  Future<List<LocalRide>> unfinishedRides([String? userId]) =>
      (select(localRides)..where(
            (r) =>
                r.status.isInValues([RideStatus.recording, RideStatus.paused]) &
                ownedBy(r, userId),
          ))
          .get();

  /// Rides belonging to [userId], or not yet claimed by anyone.
  Expression<bool> ownedBy($LocalRidesTable r, String? userId) => userId == null
      ? const Constant(true)
      : r.userId.equals(userId) | r.userId.isNull();

  /// Points not yet acknowledged by the server, for [userId]'s rides.
  Stream<int> watchPendingPointCount([String? userId]) {
    final count = localPoints.id.count();
    final query = selectOnly(localPoints)
      ..join([
        innerJoin(localRides, localRides.id.equalsExp(localPoints.rideId)),
      ])
      ..addColumns([count])
      ..where(
        localPoints.uploadState.equalsValue(UploadState.acked).not() &
            ownedBy(localRides, userId),
      );
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }
}
