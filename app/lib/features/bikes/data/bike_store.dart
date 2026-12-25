import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../domain/bike.dart';
import '../domain/bike_service.dart';

/// The rider's bikes on this phone (ADR-026). The garage reads from here,
/// so it works offline; [BikeSync] brings changes to and from the server.
class BikeStore {
  BikeStore(this._db);
  final AppDatabase _db;

  Stream<List<LocalBike>> watch(String userId) =>
      (_db.select(_db.localBikes)
            ..where((b) => b.userId.equals(userId) & b.deleted.equals(false))
            ..orderBy([
              (b) => OrderingTerm.desc(b.isDefault),
              (b) => OrderingTerm.asc(b.createdAt),
            ]))
          .watch();

  Future<List<LocalBike>> all(String userId) =>
      (_db.select(_db.localBikes)..where((b) => b.userId.equals(userId))).get();

  /// Adds or changes a bike. [photo] null keeps the current photo; use
  /// [removePhoto] to go back to the drawing. The first bike becomes the
  /// default.
  Future<void> save(
    String userId,
    Bike bike,
    DateTime now, {
    Uint8List? photo,
    bool removePhoto = false,
  }) => _db.transaction(() async {
    final existing = await (_db.select(
      _db.localBikes,
    )..where((b) => b.id.equals(bike.id))).getSingleOrNull();
    final others = (await all(userId))
        .where((b) => !b.deleted && b.id != bike.id)
        .toList();
    final makeDefault =
        bike.isDefault || others.isEmpty || !others.any((b) => b.isDefault);
    if (makeDefault) await _clearDefault(userId, now, except: bike.id);
    final photoChanged = photo != null || removePhoto;
    await _db
        .into(_db.localBikes)
        .insertOnConflictUpdate(
          LocalBikesCompanion.insert(
            id: bike.id,
            userId: userId,
            type: bike.type.name,
            brand: Value(cleanBikeText(bike.brand)),
            model: Value(cleanBikeText(bike.model)),
            nickname: Value(cleanBikeText(bike.nickname)),
            photo: Value(photoChanged ? photo : existing?.photo),
            photoPath: Value(photoChanged ? null : existing?.photoPath),
            isDefault: Value(makeDefault),
            serviceJson: Value(existing?.serviceJson),
            dirty: const Value(true),
            photoDirty: Value(photoChanged || (existing?.photoDirty ?? false)),
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );
  });

  Future<void> saveService(String id, ServicePlan plan, DateTime now) =>
      (_db.update(_db.localBikes)..where((b) => b.id.equals(id))).write(
        LocalBikesCompanion(
          serviceJson: Value(plan.toJson()),
          dirty: const Value(true),
          updatedAt: Value(now),
        ),
      );

  Future<void> setDefault(String userId, String id, DateTime now) =>
      _db.transaction(() async {
        await _clearDefault(userId, now, except: id);
        await (_db.update(_db.localBikes)..where((b) => b.id.equals(id))).write(
          LocalBikesCompanion(
            isDefault: const Value(true),
            dirty: const Value(true),
            updatedAt: Value(now),
          ),
        );
      });

  /// Marks a bike removed. Rides keep its id; on the server they lose it.
  Future<void> remove(String userId, String id, DateTime now) =>
      _db.transaction(() async {
        final bike = await (_db.select(
          _db.localBikes,
        )..where((b) => b.id.equals(id))).getSingleOrNull();
        await (_db.update(_db.localBikes)..where((b) => b.id.equals(id))).write(
          LocalBikesCompanion(
            deleted: const Value(true),
            isDefault: const Value(false),
            dirty: const Value(true),
            updatedAt: Value(now),
          ),
        );
        if (bike?.isDefault ?? false) {
          final next = (await all(userId)).where((b) => !b.deleted).toList()
            ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
          if (next.isNotEmpty) await setDefault(userId, next.first.id, now);
        }
      });

  Future<void> _clearDefault(
    String userId,
    DateTime now, {
    required String except,
  }) =>
      (_db.update(_db.localBikes)..where(
            (b) =>
                b.userId.equals(userId) &
                b.isDefault.equals(true) &
                b.id.equals(except).not(),
          ))
          .write(
            LocalBikesCompanion(
              isDefault: const Value(false),
              dirty: const Value(true),
              updatedAt: Value(now),
            ),
          );

  Future<List<LocalBike>> dirty(String userId) => (_db.select(
    _db.localBikes,
  )..where((b) => b.userId.equals(userId) & b.dirty.equals(true))).get();

  /// The server has this version; a later change stays dirty.
  Future<void> markClean(
    String id,
    DateTime sentUpdatedAt, {
    String? photoPath,
  }) async {
    final row = await (_db.select(
      _db.localBikes,
    )..where((b) => b.id.equals(id))).getSingleOrNull();
    if (row == null || row.updatedAt != sentUpdatedAt) return;
    if (row.deleted) {
      await (_db.delete(_db.localBikes)..where((b) => b.id.equals(id))).go();
      return;
    }
    await (_db.update(_db.localBikes)..where((b) => b.id.equals(id))).write(
      LocalBikesCompanion(
        dirty: const Value(false),
        photoDirty: const Value(false),
        photoPath: row.photoDirty ? Value(photoPath) : const Value.absent(),
      ),
    );
  }

  /// Bikes from the server (another phone, a reinstall). A bike changed
  /// here and not uploaded yet keeps this phone's version.
  Future<void> merge(String userId, List<RemoteBike> remote) =>
      _db.transaction(() async {
        final local = {for (final b in await all(userId)) b.id: b};
        final ids = {for (final r in remote) r.id};
        for (final r in remote) {
          final mine = local[r.id];
          if (mine != null && mine.dirty) continue;
          final keepPhoto = mine != null && mine.photoPath == r.photoPath;
          await _db
              .into(_db.localBikes)
              .insertOnConflictUpdate(
                LocalBikesCompanion.insert(
                  id: r.id,
                  userId: userId,
                  type: r.type,
                  brand: Value(r.brand),
                  model: Value(r.model),
                  nickname: Value(r.nickname),
                  photo: Value(keepPhoto ? mine.photo : r.photo),
                  photoPath: Value(r.photoPath),
                  isDefault: Value(r.isDefault),
                  serviceJson: Value(r.serviceJson ?? mine?.serviceJson),
                  // The server doesn't have the reminders yet: send them.
                  dirty: Value(
                    r.takesService &&
                        r.serviceJson == null &&
                        mine?.serviceJson != null,
                  ),
                  createdAt: r.createdAt,
                  updatedAt: r.updatedAt,
                ),
              );
        }
        // Gone from the server and nothing to upload: removed elsewhere.
        for (final b in local.values) {
          if (!ids.contains(b.id) && !b.dirty) {
            await (_db.delete(
              _db.localBikes,
            )..where((x) => x.id.equals(b.id))).go();
          }
        }
      });

  /// Rides on [bikeId] go up again, so the server learns which bike they
  /// were on once it knows the bike.
  Future<void> requeueRidesOf(String bikeId) =>
      (_db.update(_db.localRides)..where((r) => r.bikeId.equals(bikeId))).write(
        const LocalRidesCompanion(syncState: Value(SyncState.pending)),
      );
}

/// A row of the server's `bikes` table, with its photo if one was fetched.
class RemoteBike {
  const RemoteBike({
    required this.id,
    required this.type,
    required this.brand,
    required this.model,
    required this.nickname,
    required this.isDefault,
    required this.createdAt,
    required this.updatedAt,
    this.photoPath,
    this.photo,
    this.serviceJson,
    this.takesService = false,
  });

  final String id;
  final String type;
  final String brand;
  final String model;
  final String nickname;
  final bool isDefault;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? photoPath;
  final Uint8List? photo;
  final String? serviceJson;

  /// False on a server from before service reminders (ADR-033).
  final bool takesService;

  factory RemoteBike.fromRow(Map<String, dynamic> r, {Uint8List? photo}) =>
      RemoteBike(
        id: r['id'] as String,
        type: r['type'] as String,
        brand: r['brand'] as String? ?? '',
        model: r['model'] as String? ?? '',
        nickname: r['nickname'] as String? ?? '',
        isDefault: r['is_default'] as bool? ?? false,
        createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
        updatedAt: DateTime.parse(r['updated_at'] as String).toUtc(),
        photoPath: r['photo_path'] as String?,
        photo: photo,
        serviceJson: r['service'] == null ? null : jsonEncode(r['service']),
        takesService: r.containsKey('service'),
      );
}

/// A local bike in the domain's shape.
Bike bikeFromLocal(LocalBike b) => Bike(
  id: b.id,
  type: BikeKind.parse(b.type),
  brand: b.brand,
  model: b.model,
  nickname: b.nickname,
  photo: b.photo,
  isDefault: b.isDefault,
  service: ServicePlan.parse(b.serviceJson),
);
