import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';

/// Upload queue over the local ride tables (docs/04 → Sync worker).
/// Points move pending → inflight → acked; nothing is deleted before the
/// server has acknowledged it.
class SyncQueue {
  SyncQueue(this._db);
  final AppDatabase _db;

  /// Rides recorded before sign-in scoping existed belong to whoever is
  /// signed in now.
  Future<int> claimUnowned(String userId) =>
      (_db.update(_db.localRides)..where((r) => r.userId.isNull())).write(
        LocalRidesCompanion(userId: Value(userId)),
      );

  /// Points left inflight by a crash mid-request go back to pending.
  Future<int> resetInflight({required DateTime olderThan}) =>
      (_db.update(_db.localPoints)..where(
            (p) =>
                p.uploadState.equalsValue(UploadState.inflight) &
                (p.inflightSince.isNull() |
                    p.inflightSince.isSmallerThanValue(olderThan)),
          ))
          .write(
            const LocalPointsCompanion(
              uploadState: Value(UploadState.pending),
              inflightSince: Value(null),
            ),
          );

  /// Oldest ride of [userId] with unsent changes or pending points.
  Future<LocalRide?> nextRide(String userId) {
    final withPending = _db.selectOnly(_db.localPoints, distinct: true)
      ..addColumns([_db.localPoints.rideId])
      ..where(_db.localPoints.uploadState.equalsValue(UploadState.pending));
    return (_db.select(_db.localRides)
          ..where(
            (r) =>
                r.userId.equals(userId) &
                (r.syncState.equalsValue(SyncState.pending) |
                    r.id.isInQuery(withPending)),
          )
          ..orderBy([(r) => OrderingTerm.asc(r.startedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<LocalRide?> ride(String id) => (_db.select(
    _db.localRides,
  )..where((r) => r.id.equals(id))).getSingleOrNull();

  /// Up to [limit] pending points of [rideId], oldest first, marked inflight.
  Future<List<LocalPoint>> takeBatch(
    String rideId,
    DateTime now, {
    int limit = 500,
  }) => _db.transaction(() async {
    final rows =
        await (_db.select(_db.localPoints)
              ..where(
                (p) =>
                    p.rideId.equals(rideId) &
                    p.uploadState.equalsValue(UploadState.pending),
              )
              ..orderBy([(p) => OrderingTerm.asc(p.recordedAt)])
              ..limit(limit))
            .get();
    if (rows.isNotEmpty) {
      await (_db.update(
        _db.localPoints,
      )..where((p) => p.id.isIn(rows.map((r) => r.id)))).write(
        LocalPointsCompanion(
          uploadState: const Value(UploadState.inflight),
          inflightSince: Value(now),
        ),
      );
    }
    return rows;
  });

  Future<void> ack(Iterable<String> ids) => _setState(ids, UploadState.acked);

  /// Back to pending after a failed request; counts the attempt.
  Future<void> release(Iterable<String> ids) async {
    final list = ids.toList();
    if (list.isEmpty) return;
    await (_db.update(_db.localPoints)..where((p) => p.id.isIn(list))).write(
      LocalPointsCompanion.custom(
        uploadState: Constant(UploadState.pending.name),
        inflightSince: const Constant(null),
        attemptCount: _db.localPoints.attemptCount + const Constant(1),
      ),
    );
  }

  /// Marks the ride row uploaded, unless it changed after [sentUpdatedAt]
  /// (pause/finish while the request was in flight → send again).
  Future<void> markSynced(String rideId, DateTime sentUpdatedAt) =>
      (_db.update(_db.localRides)..where(
            (r) => r.id.equals(rideId) & r.updatedAt.equals(sentUpdatedAt),
          ))
          .write(const LocalRidesCompanion(syncState: Value(SyncState.synced)));

  /// Deletes a discarded ride and its points once the server knows.
  Future<void> purge(String rideId) => _db.transaction(() async {
    await (_db.delete(
      _db.localPoints,
    )..where((p) => p.rideId.equals(rideId))).go();
    await (_db.delete(
      _db.localLogEntries,
    )..where((e) => e.rideId.equals(rideId))).go();
    await (_db.delete(_db.localRides)..where((r) => r.id.equals(rideId))).go();
  });

  Future<void> _setState(Iterable<String> ids, UploadState s) async {
    final list = ids.toList();
    if (list.isEmpty) return;
    await (_db.update(_db.localPoints)..where((p) => p.id.isIn(list))).write(
      LocalPointsCompanion(
        uploadState: Value(s),
        inflightSince: const Value(null),
      ),
    );
  }

  // ---------------------------------------------------------------- wire

  static String _iso(DateTime t) => t.toUtc().toIso8601String();

  /// `p_ride` for sync_ride (docs/06). [live] is the summary so far of a ride
  /// that is still going; people following it see those numbers. [phone] is
  /// the battery and arrival time, for a live link that shows them.
  static Map<String, Object?> ridePayload(
    LocalRide r, {
    Map<String, Object?>? live,
    Map<String, Object?>? phone,
  }) => {
    'id': r.id,
    'status': r.status.name,
    'started_at': _iso(r.startedAt),
    'ended_at': r.endedAt == null ? null : _iso(r.endedAt!),
    'discovery_enabled': r.discoveryEnabled,
    'title': r.title,
    'bike_id': r.bikeId,
    if (r.reachedSafely) 'reached_safely': true,
    'phone': ?phone,
    'summary': r.summaryJson == null
        ? live ?? const <String, Object?>{}
        : jsonDecode(r.summaryJson!) as Map<String, Object?>,
  };

  /// One element of `p_points` for sync_ride (docs/06).
  static Map<String, Object?> pointPayload(LocalPoint p) => {
    'id': p.id,
    't': _iso(p.recordedAt),
    'lat': p.lat,
    'lng': p.lng,
    'acc': p.accuracyM,
    'alt': p.altitudeM,
    'spd': p.speedMps,
    'hdg': p.headingDeg,
    'src': p.source,
  };
}
