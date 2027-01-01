import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/features/evidence/data/evidence_store.dart';
import 'package:repsi_track/features/evidence/domain/log_entry.dart';
import 'package:repsi_track/features/sharing/data/share_store.dart';
import 'package:repsi_track/features/sharing/domain/live_share.dart';

void main() {
  test('v1 database (app v0.1.3) upgrades and keeps its rides', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          // local_rides exactly as schema v1 created it.
          raw.execute('''
            CREATE TABLE local_rides (
              id TEXT NOT NULL, status TEXT NOT NULL,
              started_at INTEGER NOT NULL, ended_at INTEGER NULL,
              summary_json TEXT NULL,
              discovery_enabled INTEGER NOT NULL DEFAULT 0
                CHECK (discovery_enabled IN (0, 1)),
              sync_state TEXT NOT NULL DEFAULT 'pending',
              updated_at INTEGER NOT NULL, PRIMARY KEY (id));
          ''');
          raw.execute(
            "INSERT INTO local_rides (id, status, started_at, updated_at) "
            "VALUES ('old', 'finished', 1700000000, 1700000000)",
          );
          raw.execute('PRAGMA user_version = 1');
        },
      ),
    );
    addTearDown(db.close);

    final old = await (db.select(
      db.localRides,
    )..where((r) => r.id.equals('old'))).getSingle();
    expect(old.pausesJson, '[]');
    expect(old.userId, isNull, reason: 'claimed by the next signed-in rider');
    expect(old.status, RideStatus.finished);
  });

  test(
    'v2 database (app v0.1.6) gets live links and keeps its rides',
    () async {
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            // local_rides exactly as schema v2 left it.
            raw.execute('''
            CREATE TABLE local_rides (
              id TEXT NOT NULL, status TEXT NOT NULL,
              started_at INTEGER NOT NULL, ended_at INTEGER NULL,
              summary_json TEXT NULL,
              discovery_enabled INTEGER NOT NULL DEFAULT 0
                CHECK (discovery_enabled IN (0, 1)),
              sync_state TEXT NOT NULL DEFAULT 'pending',
              updated_at INTEGER NOT NULL,
              pauses_json TEXT NOT NULL DEFAULT '[]',
              user_id TEXT NULL, PRIMARY KEY (id));
          ''');
            raw.execute(
              "INSERT INTO local_rides (id, status, started_at, updated_at, user_id) "
              "VALUES ('old', 'finished', 1700000000, 1700000000, 'u1')",
            );
            raw.execute('PRAGMA user_version = 2');
          },
        ),
      );
      addTearDown(db.close);

      expect((await db.select(db.localRides).get()).single.userId, 'u1');
      final store = ShareStore(db);
      final at = DateTime.utc(2026, 12, 18, 6);
      final link = LiveShare(
        id: 's1',
        token: LiveShare.newToken(),
        options: const ShareOptions(length: ShareLength.oneHour),
        createdAt: at,
        expiresAt: at.add(const Duration(hours: 1)),
      );
      await store.save('u1', link);
      expect((await store.active('u1', at))!.token, link.token);
    },
  );

  test('v3 database (app v0.1.8) gets the ride log, keeps rides', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute('''
            CREATE TABLE local_rides (
              id TEXT NOT NULL, status TEXT NOT NULL,
              started_at INTEGER NOT NULL, ended_at INTEGER NULL,
              summary_json TEXT NULL,
              discovery_enabled INTEGER NOT NULL DEFAULT 0
                CHECK (discovery_enabled IN (0, 1)),
              sync_state TEXT NOT NULL DEFAULT 'pending',
              updated_at INTEGER NOT NULL,
              pauses_json TEXT NOT NULL DEFAULT '[]',
              user_id TEXT NULL, PRIMARY KEY (id));
          ''');
          raw.execute(
            "INSERT INTO local_rides (id, status, started_at, updated_at, user_id) "
            "VALUES ('old', 'recording', 1700000000, 1700000000, 'u1')",
          );
          raw.execute(
            'CREATE TABLE local_shares (id TEXT NOT NULL PRIMARY KEY, '
            'user_id TEXT NOT NULL, token TEXT NOT NULL, ride_id TEXT, '
            'length TEXT NOT NULL, show_name INTEGER NOT NULL, '
            'show_numbers INTEGER NOT NULL, show_route INTEGER NOT NULL, '
            'created_at INTEGER NOT NULL, expires_at INTEGER NOT NULL, '
            'synced INTEGER NOT NULL DEFAULT 0, '
            'stopped INTEGER NOT NULL DEFAULT 0)',
          );
          raw.execute('PRAGMA user_version = 3');
        },
      ),
    );
    addTearDown(db.close);

    final ride = (await db.unfinishedRides('u1')).single;
    expect(ride.attempt, isNull);
    final log = EvidenceStore(db);
    await log.addEntry(
      'old',
      LogEntry(
        id: 'e1',
        kind: LogKind.checkpoint,
        at: DateTime.utc(2026, 12, 19),
        distanceM: 5,
        place: 'Nagpur',
      ),
    );
    expect((await log.watchLog('old').first).single.place, 'Nagpur');
  });

  test('v6 to v8: bikes, rides and links stay', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute(
            'CREATE TABLE local_bikes (id TEXT NOT NULL PRIMARY KEY, '
            'user_id TEXT NOT NULL, type TEXT NOT NULL, '
            "brand TEXT NOT NULL DEFAULT '', model TEXT NOT NULL DEFAULT '', "
            "nickname TEXT NOT NULL DEFAULT '', photo BLOB, photo_path TEXT, "
            'photo_dirty INTEGER NOT NULL DEFAULT 0, '
            'is_default INTEGER NOT NULL DEFAULT 0, '
            'deleted INTEGER NOT NULL DEFAULT 0, '
            'dirty INTEGER NOT NULL DEFAULT 1, '
            'created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
          );
          raw.execute(
            'INSERT INTO local_bikes (id, user_id, type, created_at, updated_at) '
            "VALUES ('b', 'u1', 'road', 1700000000, 1700000000)",
          );
          raw.execute(
            'CREATE TABLE local_shares (id TEXT NOT NULL PRIMARY KEY, '
            'user_id TEXT NOT NULL, token TEXT NOT NULL, ride_id TEXT, '
            'length TEXT NOT NULL, show_name INTEGER NOT NULL, '
            'show_numbers INTEGER NOT NULL, show_route INTEGER NOT NULL, '
            'created_at INTEGER NOT NULL, expires_at INTEGER NOT NULL, '
            'synced INTEGER NOT NULL DEFAULT 0, '
            'stopped INTEGER NOT NULL DEFAULT 0)',
          );
          raw.execute(
            'CREATE TABLE local_rides (id TEXT NOT NULL PRIMARY KEY, '
            'user_id TEXT, status TEXT NOT NULL, '
            'started_at INTEGER NOT NULL, ended_at INTEGER, '
            "summary_json TEXT, pauses_json TEXT NOT NULL DEFAULT '[]', "
            'attempt TEXT, title TEXT, bike_id TEXT, '
            'discovery_enabled INTEGER NOT NULL DEFAULT 0, '
            "sync_state TEXT NOT NULL DEFAULT 'pending', "
            'updated_at INTEGER NOT NULL)',
          );
          raw.execute(
            'INSERT INTO local_rides (id, user_id, status, started_at, updated_at) '
            "VALUES ('r', 'u1', 'finished', 1700000000, 1700000000)",
          );
          raw.execute(
            'INSERT INTO local_shares (id, user_id, token, length, show_name, '
            'show_numbers, show_route, created_at, expires_at) '
            "VALUES ('s', 'u1', 't', 'ride', 1, 1, 1, 1700000000, 1700000000)",
          );
          raw.execute('PRAGMA user_version = 6');
        },
      ),
    );
    addTearDown(db.close);
    expect((await db.select(db.localBikes).get()).single.serviceJson, isNull);
    await db
        .update(db.localBikes)
        .write(const LocalBikesCompanion(serviceJson: Value('{}')));
    expect((await db.select(db.localBikes).get()).single.serviceJson, '{}');
    // v8: road notes, and links made before it don't show arrival times.
    expect((await db.select(db.localRides).get()).single.reachedSafely, false);
    expect((await db.select(db.localShares).get()).single.showArrival, false);
    expect(await db.select(db.localRoadNotes).get(), isEmpty);
  });
}
