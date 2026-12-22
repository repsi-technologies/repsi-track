import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/features/rides/data/local_ride_mapper.dart';
import 'package:repsi_track/features/rides/data/ride_history_repository.dart';
import 'package:repsi_track/features/rides/domain/ride_models.dart';
import 'package:repsi_track/features/rides/presentation/ride_name_sheet.dart';
import 'package:repsi_track/features/sync/data/sync_queue.dart';
import 'package:repsi_track/features/tracking/data/local_ride_store.dart';

void main() {
  group('cleanRideName', () {
    test('trims, folds spaces and drops blanks', () {
      expect(cleanRideName('  Coimbatore   to  Ooty '), 'Coimbatore to Ooty');
      expect(cleanRideName('   '), isNull);
      expect(cleanRideName(null), isNull);
    });
    test('caps the length', () {
      expect(cleanRideName('a' * 200), hasLength(RideRecord.maxNameLength));
    });
  });

  group('stored name', () {
    late AppDatabase db;
    late LocalRideStore store;
    final t0 = DateTime.utc(2026, 12, 22, 9); // 14:30 IST: once "Afternoon"
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      store = LocalRideStore(db);
      await store.createRide(id: 'r1', startedAt: t0, userId: 'u1');
    });
    tearDown(() => db.close());

    Future<LocalRide> row() =>
        (db.select(db.localRides)..where((r) => r.id.equals('r1'))).getSingle();

    test('an unnamed ride is never given a time-of-day name', () async {
      final r = rideRecordFromLocal(await row(), const []);
      expect(r.title, RideRecord.untitled);
      expect(r.isNamed, isFalse);
      expect(SyncQueue.ridePayload(await row())['title'], isNull);
    });

    test('renaming stores it and queues the ride for upload', () async {
      await (db.update(db.localRides))
          .write(const LocalRidesCompanion(syncState: Value(SyncState.synced)));
      final later = t0.add(const Duration(hours: 2));
      await store.rename('r1', 'Sunday hills', later);
      final r = await row();
      expect(r.title, 'Sunday hills');
      expect(r.syncState, SyncState.pending);
      expect(r.updatedAt.toUtc(), later);
      expect(rideRecordFromLocal(r, const []).title, 'Sunday hills');
      expect(SyncQueue.ridePayload(r)['title'], 'Sunday hills');
      expect(await store.has('r1'), isTrue);
      expect(await store.has('nope'), isFalse);
    });
  });

  test('server history row carries the name', () {
    Map<String, dynamic> row(String? title) => {
      'id': 'x',
      'title': title,
      'started_at': '2026-12-18T09:00:00+00:00',
    };
    expect(
      RideHistoryRepository.rideRecordFromRow(row('Club ride')).title,
      'Club ride',
    );
    final unnamed = RideHistoryRepository.rideRecordFromRow(row(null));
    expect(unnamed.title, RideRecord.untitled);
    expect(unnamed.name, isNull);
  });

  testWidgets('the sheet starts empty, with a hint, and Skip saves nothing', (
    tester,
  ) async {
    String? result = 'unset';
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await showRideNameSheet(context, justFinished: true),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const Key('ride-name-field')),
    );
    expect(field.controller!.text, isEmpty);
    expect(field.decoration!.hintText, isNotEmpty);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('ride-name-field')), 'Ooty');
    await tester.tap(find.text('Save name'));
    await tester.pumpAndSettle();
    expect(result, 'Ooty');
  });
}
