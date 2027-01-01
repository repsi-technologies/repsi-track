import 'package:drift/drift.dart';

import '../../features/evidence/domain/log_entry.dart' show LogKind;
import '../../features/road_notes/domain/road_note.dart'
    show RoadNoteChange, RoadNoteKind;
import '../../features/sharing/domain/live_share.dart' show ShareLength;

/// Local ride sessions. Source of truth while a ride is active; the server
/// copy is updated by the sync worker (docs/04-tracking-and-sync.md).
@DataClassName('LocalRide')
class LocalRides extends Table {
  TextColumn get id => text()(); // UUIDv7, generated on device

  /// Who recorded it. Only that account uploads or sees it, so a shared
  /// phone never mixes riders' data. Null for rides from before sign-in
  /// scoping; the next signed-in user claims those.
  TextColumn get userId => text().nullable()();
  TextColumn get status => textEnum<RideStatus>()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get summaryJson => text().nullable()();

  /// Pauses as JSON `[[startMs, endMs|null], …]`; lets a killed app rebuild
  /// elapsed time and skip paused gaps.
  TextColumn get pausesJson => text().withDefault(const Constant('[]'))();

  /// Name of a record attempt ("Kashmir to Kanyakumari"); null for an
  /// ordinary ride. An attempt's clock never stops (ADR-022).
  TextColumn get attempt => text().nullable()();

  /// The name the rider gave the ride; null until they name it. The app
  /// never makes one up (no "Morning ride").
  TextColumn get title => text().nullable()();

  /// The bike ridden (`local_bikes.id`); null when the rider has no bikes
  /// or didn't pick one.
  TextColumn get bikeId => text().nullable()();

  /// The rider said at the finish that they reached safely; people with the
  /// live link are told (ADR-039).
  BoolColumn get reachedSafely =>
      boolean().withDefault(const Constant(false))();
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

/// Live links made on this phone (ADR-019). A row goes when the link is over,
/// or when the server has confirmed that it was stopped.
@DataClassName('LocalShare')
class LocalShares extends Table {
  TextColumn get id => text()(); // UUIDv7, also the id on the server
  TextColumn get userId => text()();

  /// The secret part of the link; the server only gets its hash.
  TextColumn get token => text()();
  TextColumn get rideId => text().nullable()();
  TextColumn get length => textEnum<ShareLength>()();
  BoolColumn get showName => boolean()();
  BoolColumn get showNumbers => boolean()();
  BoolColumn get showRoute => boolean()();

  /// Arrival time and phone battery (ADR-039).
  BoolColumn get showArrival => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime()();

  /// The server knows the link as it is now.
  BoolColumn get synced => boolean().withDefault(const Constant(false))();

  /// Stopped by the rider; the server may not know yet.
  BoolColumn get stopped => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// The rider's log of a ride: checkpoints, breaks, incidents and witnesses
/// (ADR-022). On this phone only; it leaves it in an evidence export.
@DataClassName('LocalLogEntry')
@TableIndex(name: 'local_log_ride_idx', columns: {#rideId, #at})
class LocalLogEntries extends Table {
  TextColumn get id => text()();
  TextColumn get rideId => text().references(LocalRides, #id)();
  TextColumn get kind => textEnum<LogKind>()();
  DateTimeColumn get at => dateTime()();

  /// Null when there was no GPS fix close to [at].
  RealColumn get lat => real().nullable()();
  RealColumn get lng => real().nullable()();
  RealColumn get accuracyM => real().nullable()();
  RealColumn get distanceM => real()();
  TextColumn get place => text().withDefault(const Constant(''))();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get witnessName => text().withDefault(const Constant(''))();
  TextColumn get witnessContact => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// The rider's bikes (ADR-026). This phone's copy is what the app shows;
/// changes go to the server's `bikes` table when online.
@DataClassName('LocalBike')
class LocalBikes extends Table {
  TextColumn get id => text()(); // UUIDv7, made on the phone
  TextColumn get userId => text()();

  /// `BikeType.name`: road, gravel, mtb, hybrid, tt, ebike, fixie,
  /// folding, kids, other.
  TextColumn get type => text()();
  TextColumn get brand => text().withDefault(const Constant(''))();
  TextColumn get model => text().withDefault(const Constant(''))();
  TextColumn get nickname => text().withDefault(const Constant(''))();

  /// The rider's own photo, small JPEG. Null: the built-in drawing.
  BlobColumn get photo => blob().nullable()();

  /// Where the photo is in Storage (`bike-photos/{user}/{bike}.jpg`); null
  /// while not uploaded.
  TextColumn get photoPath => text().nullable()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();

  /// Service reminders the rider changed, as JSON (`ServicePlan`); null: the
  /// usual ones.
  TextColumn get serviceJson => text().nullable()();

  /// Removed by the rider; kept until the server knows, then deleted.
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  /// Changed here and not yet on the server.
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();
  BoolColumn get photoDirty => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Notes on the road (ADR-037): the rider's own, and those of others along
/// the way, kept here so they work without internet.
@DataClassName('LocalRoadNote')
class LocalRoadNotes extends Table {
  TextColumn get id => text()(); // UUIDv7, made by the phone of the writer

  /// Whose copy this is, not who wrote it: the server never says that.
  TextColumn get userId => text()();
  TextColumn get kind => textEnum<RoadNoteKind>()();
  RealColumn get lat => real()();
  RealColumn get lng => real()();
  DateTimeColumn get notedAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime()();
  BoolColumn get mine => boolean().withDefault(const Constant(false))();

  /// What the server hasn't been told yet; null when it knows everything.
  TextColumn get change => textEnum<RoadNoteChange>().nullable()();

  @override
  Set<Column> get primaryKey => {id, userId};
}

enum RideStatus { recording, paused, finished, discarded }

enum SyncState { pending, synced }

enum UploadState { pending, inflight, acked }
