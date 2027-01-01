import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/models/geo_point.dart';
import '../domain/road_note.dart';

/// Road notes on this phone. A change made here stays until the server has
/// confirmed it.
class RoadNoteStore {
  RoadNoteStore(this._db);
  final AppDatabase _db;

  static RoadNote _note(LocalRoadNote r) => RoadNote(
    id: r.id,
    kind: r.kind,
    at: GeoPoint(r.lat, r.lng),
    notedAt: r.notedAt.toUtc(),
    expiresAt: r.expiresAt.toUtc(),
    mine: r.mine,
    change: r.change,
  );

  /// Notes to show. Not those the rider took back or said are gone.
  Stream<List<RoadNote>> watch(String userId) =>
      (_db.select(_db.localRoadNotes)..where(
            (n) =>
                n.userId.equals(userId) &
                (n.change.isNull() |
                    n.change.isInValues([
                      RoadNoteChange.add,
                      RoadNoteChange.still,
                    ])),
          ))
          .map(_note)
          .watch();

  Future<void> add(String userId, RoadNote n) => _db
      .into(_db.localRoadNotes)
      .insert(_row(userId, n), mode: InsertMode.insertOrIgnore);

  static LocalRoadNotesCompanion _row(String userId, RoadNote n) =>
      LocalRoadNotesCompanion.insert(
        id: n.id,
        userId: userId,
        kind: n.kind,
        lat: n.at.lat,
        lng: n.at.lng,
        notedAt: n.notedAt,
        expiresAt: n.expiresAt,
        mine: Value(n.mine),
        change: Value(n.change),
      );

  Expression<bool> _is($LocalRoadNotesTable n, String userId, String id) =>
      n.id.equals(id) & n.userId.equals(userId);

  /// Remembers an answer. A note the server never got is simply deleted.
  Future<void> answer(String userId, String id, RoadNoteChange change) =>
      _db.transaction(() async {
        final row = await (_db.select(
          _db.localRoadNotes,
        )..where((n) => _is(n, userId, id))).getSingleOrNull();
        if (row == null) return;
        if (row.change == RoadNoteChange.add) {
          if (change != RoadNoteChange.still) await delete(userId, id);
          return;
        }
        await (_db.update(_db.localRoadNotes)..where((n) => _is(n, userId, id)))
            .write(LocalRoadNotesCompanion(change: Value(change)));
      });

  Future<List<RoadNote>> changed(String userId) =>
      (_db.select(_db.localRoadNotes)
            ..where((n) => n.userId.equals(userId) & n.change.isNotNull())
            ..orderBy([(n) => OrderingTerm.asc(n.notedAt)]))
          .map(_note)
          .get();

  /// The server knows about [change]. A newer one made meanwhile stays.
  Future<void> settled(String userId, String id, RoadNoteChange change) async {
    Expression<bool> same($LocalRoadNotesTable n) =>
        _is(n, userId, id) & n.change.equalsValue(change);
    if (change == RoadNoteChange.remove || change == RoadNoteChange.gone) {
      await (_db.delete(_db.localRoadNotes)..where(same)).go();
    } else {
      await (_db.update(
        _db.localRoadNotes,
      )..where(same)).write(const LocalRoadNotesCompanion(change: Value(null)));
    }
  }

  Future<void> delete(String userId, String id) =>
      (_db.delete(_db.localRoadNotes)..where((n) => _is(n, userId, id))).go();

  /// Takes over what the server has in an area ([covers]): notes that are no
  /// longer there go, unless the rider's own change is still waiting.
  Future<void> merge(
    String userId,
    List<RoadNote> fetched,
    bool Function(GeoPoint) covers,
    DateTime now,
  ) => _db.transaction(() async {
    final here = await (_db.select(
      _db.localRoadNotes,
    )..where((n) => n.userId.equals(userId))).get();
    final ids = {for (final n in fetched) n.id};
    final waiting = {
      for (final r in here)
        if (r.change != null) r.id,
    };
    final old = [
      for (final r in here)
        if (r.change == null &&
            !ids.contains(r.id) &&
            (!r.expiresAt.isAfter(now) || covers(GeoPoint(r.lat, r.lng))))
          r.id,
    ];
    for (var i = 0; i < old.length; i += 500) {
      final some = old.sublist(i, i + 500 > old.length ? old.length : i + 500);
      await (_db.delete(
        _db.localRoadNotes,
      )..where((n) => n.userId.equals(userId) & n.id.isIn(some))).go();
    }
    await _db.batch(
      (b) => b.insertAllOnConflictUpdate(_db.localRoadNotes, [
        for (final n in fetched)
          if (!waiting.contains(n.id)) _row(userId, n),
      ]),
    );
  });
}
