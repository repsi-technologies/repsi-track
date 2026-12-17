import 'package:drift/drift.dart';

/// Local ride sessions. Source of truth while a ride is active; the server
/// copy is updated by the sync worker (docs/04-tracking-and-sync.md).
@DataClassName('LocalRide')
class LocalRides extends Table {
  TextColumn get id => text()(); // UUIDv7, generated on device
  TextColumn get status => textEnum<RideStatus>()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get summaryJson => text().nullable()();
  BoolColumn get discoveryEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get syncState =>
      textEnum<SyncState>().withDefault(Constant(SyncState.pending.name))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Every accepted GPS point. Never deleted before the server acknowledges it.
@DataClassName('LocalPoint')
@TableIndex(
  name: 'local_points_upload_idx',
  columns: {#uploadState, #recordedAt},
)
@TableIndex(name: 'local_points_ride_idx', columns: {#rideId, #recordedAt})
class LocalPoints extends Table {
  TextColumn get id => text()(); // UUIDv7 → idempotent upload
  TextColumn get rideId => text().references(LocalRides, #id)();
  DateTimeColumn get recordedAt => dateTime()();
  RealColumn get lat => real()();
  RealColumn get lng => real()();
  RealColumn get accuracyM => real()();
  RealColumn get altitudeM => real().nullable()();
  RealColumn get speedMps => real().nullable()();
  RealColumn get headingDeg => real().nullable()();
  TextColumn get source => text()();
  TextColumn get uploadState =>
      textEnum<UploadState>().withDefault(Constant(UploadState.pending.name))();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get inflightSince => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Non-point server operations (ride upsert/finish, share create…) queued
/// while offline.
@DataClassName('OutboxItem')
class Outbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()();
  TextColumn get payloadJson => text()();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

enum RideStatus { recording, paused, finished, discarded }

enum SyncState { pending, synced }

enum UploadState { pending, inflight, acked }
