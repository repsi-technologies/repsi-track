import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [LocalRides, LocalPoints, Outbox])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefault());

  static QueryExecutor _openDefault() => driftDatabase(name: 'repsi_track');

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      // WAL keeps point writes cheap while the sync worker reads.
      await customStatement('PRAGMA journal_mode=WAL');
      await customStatement('PRAGMA foreign_keys=ON');
    },
  );

  /// Rides left in recording/paused state, e.g. after the app was killed.
  Future<List<LocalRide>> unfinishedRides() =>
      (select(localRides)..where(
            (r) =>
                r.status.isInValues([RideStatus.recording, RideStatus.paused]),
          ))
          .get();

  Stream<int> watchPendingPointCount() {
    final count = localPoints.id.count();
    final query = selectOnly(localPoints)
      ..addColumns([count])
      ..where(localPoints.uploadState.equalsValue(UploadState.acked).not());
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }
}
