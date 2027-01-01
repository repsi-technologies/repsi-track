import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/utils/ids.dart';
import '../domain/location_sample.dart';
import '../domain/ride_summary.dart';
import '../domain/track_point.dart';

/// Drift persistence for rides being recorded. Every accepted point is
/// written here before anything else happens with it (CLAUDE.md).
class LocalRideStore {
  LocalRideStore(this._db);
  final AppDatabase _db;

  Future<void> createRide({
    required String id,
    required DateTime startedAt,
    String? userId,
    bool discovery = false,
    String? attempt,
    String? bikeId,
  }) => _db
      .into(_db.localRides)
      .insert(
        LocalRidesCompanion.insert(
          id: id,
          userId: Value(userId),
          status: RideStatus.recording,
          startedAt: startedAt,
          updatedAt: startedAt,
          discoveryEnabled: Value(discovery),
          attempt: Value(attempt),
          bikeId: Value(bikeId),
        ),
      );

  /// One small transaction per point: a crash loses at most the fix in hand.
  Future<String> insertPoint(String rideId, LocationSample s) async {
    final id = newId();
    await _db
        .into(_db.localPoints)
        .insert(
          LocalPointsCompanion.insert(
            id: id,
            rideId: rideId,
            recordedAt: s.timestampUtc,
            lat: s.lat,
            lng: s.lng,
            accuracyM: s.accuracyM,
            altitudeM: Value(s.altitudeM),
            speedMps: Value(s.speedMps),
            headingDeg: Value(s.headingDeg),
            source: s.source.wireName,
          ),
        );
    return id;
  }

  /// Many points at once, for an imported file: one transaction.
  Future<void> insertPoints(String rideId, List<LocationSample> samples) =>
      _db.batch((b) {
        b.insertAll(_db.localPoints, [
          for (final s in samples)
            LocalPointsCompanion.insert(
              id: newId(),
              rideId: rideId,
              recordedAt: s.timestampUtc,
              lat: s.lat,
              lng: s.lng,
              accuracyM: s.accuracyM,
              altitudeM: Value(s.altitudeM),
              speedMps: Value(s.speedMps),
              headingDeg: Value(s.headingDeg),
              source: s.source.wireName,
            ),
        ]);
      });

  /// A ride of [userId] that started within [slack] of [t] (an import seen
  /// before).
  Future<bool> hasRideStartedNear(
    String? userId,
    DateTime t, {
    Duration slack = const Duration(seconds: 5),
  }) async {
    final rows =
        await (_db.select(_db.localRides)..where(
              (r) =>
                  _db.ownedBy(r, userId) &
                  r.startedAt.isBetweenValues(t.subtract(slack), t.add(slack)),
            ))
            .get();
    return rows.isNotEmpty;
  }

  Future<void> setState(
    String rideId,
    RideStatus status,
    List<PauseSpan> pauses,
    DateTime now,
  ) => (_db.update(_db.localRides)..where((r) => r.id.equals(rideId))).write(
    LocalRidesCompanion(
      status: Value(status),
      pausesJson: Value(encodePauses(pauses)),
      syncState: const Value(SyncState.pending),
      updatedAt: Value(now),
    ),
  );

  Future<void> finish(
    String rideId, {
    required DateTime endedAt,
    required List<PauseSpan> pauses,
    required RideSummary summary,
    bool reachedSafely = false,
  }) => (_db.update(_db.localRides)..where((r) => r.id.equals(rideId))).write(
    LocalRidesCompanion(
      status: const Value(RideStatus.finished),
      endedAt: Value(endedAt),
      pausesJson: Value(encodePauses(pauses)),
      summaryJson: Value(jsonEncode(summary.toJson())),
      reachedSafely: Value(reachedSafely),
      syncState: const Value(SyncState.pending),
      updatedAt: Value(endedAt),
    ),
  );

  Future<bool> has(String rideId) async =>
      await (_db.select(
        _db.localRides,
      )..where((r) => r.id.equals(rideId))).getSingleOrNull() !=
      null;

  /// Names (or with null, un-names) a ride. Marked for upload, so the
  /// server copy gets the name too.
  Future<void> rename(String rideId, String? title, DateTime now) =>
      (_db.update(_db.localRides)..where((r) => r.id.equals(rideId))).write(
        LocalRidesCompanion(
          title: Value(title),
          syncState: const Value(SyncState.pending),
          updatedAt: Value(now),
        ),
      );

  /// Which bike the ride was on; null for none. Uploaded again.
  Future<void> setBike(String rideId, String? bikeId, DateTime now) =>
      (_db.update(_db.localRides)..where((r) => r.id.equals(rideId))).write(
        LocalRidesCompanion(
          bikeId: Value(bikeId),
          syncState: const Value(SyncState.pending),
          updatedAt: Value(now),
        ),
      );

  /// Marks the ride discarded. Its points stay until the sync worker has
  /// told the server (points are never deleted before an ack).
  Future<void> discard(String rideId, DateTime now) =>
      (_db.update(_db.localRides)..where((r) => r.id.equals(rideId))).write(
        LocalRidesCompanion(
          status: const Value(RideStatus.discarded),
          endedAt: Value(now),
          syncState: const Value(SyncState.pending),
          updatedAt: Value(now),
        ),
      );

  Future<LocalRide?> unfinishedRide([String? userId]) async {
    final rides = await _db.unfinishedRides(userId);
    rides.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return rides.isEmpty ? null : rides.first;
  }

  Future<List<TrackPoint>> points(String rideId) async {
    final rows =
        await (_db.select(_db.localPoints)
              ..where((p) => p.rideId.equals(rideId))
              ..orderBy([(p) => OrderingTerm.asc(p.recordedAt)]))
            .get();
    return [
      for (final r in rows)
        TrackPoint(
          lat: r.lat,
          lng: r.lng,
          timeUtc: r.recordedAt.toUtc(),
          accuracyM: r.accuracyM,
          altitudeM: r.altitudeM,
          speedMps: r.speedMps,
        ),
    ];
  }

  /// How many points of a ride are on this phone.
  Future<int> pointCount(String rideId) async {
    final n = _db.localPoints.id.count();
    final q = _db.selectOnly(_db.localPoints)
      ..addColumns([n])
      ..where(_db.localPoints.rideId.equals(rideId));
    return (await q.getSingle()).read(n) ?? 0;
  }

  Stream<List<LocalRide>> watchFinished([String? userId]) =>
      (_db.select(_db.localRides)
            ..where(
              (r) =>
                  r.status.equalsValue(RideStatus.finished) &
                  _db.ownedBy(r, userId),
            )
            ..orderBy([(r) => OrderingTerm.desc(r.startedAt)]))
          .watch();

  static String encodePauses(List<PauseSpan> pauses) =>
      jsonEncode([for (final p in pauses) p.toJson()]);

  static List<PauseSpan> decodePauses(String json) => [
    for (final p in jsonDecode(json) as List<dynamic>)
      PauseSpan.fromJson(p as List<dynamic>),
  ];
}
