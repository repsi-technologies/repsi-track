import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../domain/live_share.dart';

/// Live links on this phone, so a link survives the app being closed and a
/// stop asked for offline still reaches the server.
class ShareStore {
  ShareStore(this._db);
  final AppDatabase _db;

  Future<void> save(String userId, LiveShare s) => _db
      .into(_db.localShares)
      .insertOnConflictUpdate(
        LocalSharesCompanion.insert(
          id: s.id,
          userId: userId,
          token: s.token,
          rideId: Value(s.rideId),
          length: s.options.length,
          showName: s.options.showName,
          showNumbers: s.options.showNumbers,
          showRoute: s.options.showRoute,
          showArrival: Value(s.options.showArrival),
          createdAt: s.createdAt,
          expiresAt: s.expiresAt,
          synced: Value(s.synced),
        ),
      );

  /// The rider's working link, or null. Forgets links that ran out, or whose
  /// ride ended while the app was closed.
  Future<LiveShare?> active(String userId, DateTime now) async {
    final rows =
        await (_db.select(_db.localShares)
              ..where((s) => s.userId.equals(userId) & s.stopped.equals(false))
              ..orderBy([(s) => OrderingTerm.desc(s.createdAt)]))
            .get();
    LiveShare? found;
    for (final r in rows) {
      var over = !r.expiresAt.isAfter(now);
      if (!over && r.length == ShareLength.ride && r.rideId != null) {
        final ride = await (_db.select(
          _db.localRides,
        )..where((x) => x.id.equals(r.rideId!))).getSingleOrNull();
        over =
            ride == null ||
            ride.status == RideStatus.finished ||
            ride.status == RideStatus.discarded;
      }
      if (over) {
        await delete(r.id);
      } else {
        found ??= LiveShare(
          id: r.id,
          token: r.token,
          rideId: r.rideId,
          options: ShareOptions(
            length: r.length,
            showName: r.showName,
            showNumbers: r.showNumbers,
            showRoute: r.showRoute,
            showArrival: r.showArrival,
          ),
          createdAt: r.createdAt.toUtc(),
          expiresAt: r.expiresAt.toUtc(),
          synced: r.synced,
        );
      }
    }
    return found;
  }

  /// Remembers that the link must be stopped until the server confirms.
  Future<void> markStopped(String id) =>
      (_db.update(_db.localShares)..where((s) => s.id.equals(id))).write(
        const LocalSharesCompanion(stopped: Value(true)),
      );

  Future<List<String>> stopped(String userId) async => [
    for (final r in await (_db.select(
      _db.localShares,
    )..where((s) => s.userId.equals(userId) & s.stopped.equals(true))).get())
      r.id,
  ];

  Future<void> delete(String id) =>
      (_db.delete(_db.localShares)..where((s) => s.id.equals(id))).go();
}
