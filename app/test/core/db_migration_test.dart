import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';

void main() {
  test('v1 database (app v0.1.3) upgrades to v2 and keeps its rides', () async {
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
}
