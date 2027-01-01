import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:logging/logging.dart';

import '../../features/evidence/domain/log_entry.dart' show LogKind;
import '../../features/road_notes/domain/road_note.dart'
    show RoadNoteChange, RoadNoteKind;
import '../../features/sharing/domain/live_share.dart' show ShareLength;
import 'keep_storage_stub.dart'
    if (dart.library.js_interop) 'keep_storage_web.dart';
import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

final _log = Logger('db');

@DriftDatabase(
  tables: [
    LocalRides,
    LocalPoints,
    LocalShares,
    Outbox,
    LocalLogEntries,
    LocalBikes,
    LocalRoadNotes,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefault());

  /// On the website SQLite runs as WebAssembly and stores in the browser. Both
  /// files are in `web/` and must match the drift and sqlite3 versions in
  /// pubspec.lock (ADR-024).
  static QueryExecutor _openDefault() => driftDatabase(
    name: 'repsi_track',
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
      onResult: (r) {
        _log.info('browser storage: ${r.chosenImplementation.name}');
        keepStorage();
      },
    ),
  );

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(localRides, localRides.pausesJson);
        await m.addColumn(localRides, localRides.userId);
      }
      if (from < 3) {
        await m.createTable(localShares);
      } else if (from < 8) {
        await m.addColumn(localShares, localShares.showArrival);
      }
      if (from < 4) {
        await m.addColumn(localRides, localRides.attempt);
        await m.createTable(localLogEntries);
        await m.createIndex(localLogRideIdx);
      }
      if (from < 5) await m.addColumn(localRides, localRides.title);
      if (from < 6) {
        await m.addColumn(localRides, localRides.bikeId);
        await m.createTable(localBikes);
      } else if (from < 7) {
        await m.addColumn(localBikes, localBikes.serviceJson);
      }
      if (from < 8) {
        await m.addColumn(localRides, localRides.reachedSafely);
        await m.createTable(localRoadNotes);
      }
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

  /// Everything on this phone that belongs to [userId], for good.
  Future<void> deleteAllOf(String userId) => transaction(() async {
    final rides = selectOnly(localRides)
      ..addColumns([localRides.id])
      ..where(ownedBy(localRides, userId));
    await (delete(localPoints)..where((p) => p.rideId.isInQuery(rides))).go();
    await (delete(
      localLogEntries,
    )..where((e) => e.rideId.isInQuery(rides))).go();
    await (delete(localRides)..where((r) => ownedBy(r, userId))).go();
    await (delete(localShares)..where((s) => s.userId.equals(userId))).go();
    await (delete(localBikes)..where((b) => b.userId.equals(userId))).go();
    await (delete(localRoadNotes)..where((n) => n.userId.equals(userId))).go();
  });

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
        // Not "anything but acked": that can't use the index, and this count
        // runs again after every point of a ride of hundreds of thousands.
        localPoints.uploadState.isInValues([
              UploadState.pending,
              UploadState.inflight,
            ]) &
            ownedBy(localRides, userId),
      );
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }
}
