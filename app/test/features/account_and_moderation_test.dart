import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/config/links.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/features/auth/application/account_controller.dart';
import 'package:repsi_track/features/auth/application/auth_providers.dart';
import 'package:repsi_track/features/auth/data/auth_repository.dart';
import 'package:repsi_track/features/auth/presentation/login_screen.dart';
import 'package:repsi_track/features/groups/presentation/groups_screen.dart';
import 'package:repsi_track/features/profile/application/profile_providers.dart';
import 'package:repsi_track/features/profile/domain/profile.dart';
import 'package:repsi_track/features/safety/application/moderation_providers.dart';
import 'package:repsi_track/features/safety/data/moderation_repository.dart';
import 'package:repsi_track/features/safety/domain/moderation.dart';
import 'package:repsi_track/features/safety/presentation/blocked_riders_screen.dart';
import 'package:repsi_track/features/safety/presentation/report_sheet.dart';
import 'package:repsi_track/features/settings/presentation/delete_account_dialog.dart';
import 'package:repsi_track/features/settings/presentation/privacy_settings_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthRetryableFetchException;

class _Auth extends Fake implements AuthRepository {
  bool offline = false;
  final calls = <String>[];

  @override
  String? get currentUserId => 'me';
  @override
  Future<void> deleteAccount() async {
    if (offline) throw Exception('offline');
    calls.add('delete');
  }

  @override
  Future<void> signInWithPassword(String email, String password) async =>
      calls.add('$email/$password');
  @override
  Future<void> forgetSession() async => calls.add('forget');
}

class _Moderation extends Fake implements ModerationRepository {
  final blockedIds = {'p3': 'Kiran Das'};
  final reports = <(String, String, ReportReason, String)>[];
  bool offline = false;

  @override
  Future<List<BlockedRider>> blocked() async => [
    for (final e in blockedIds.entries) BlockedRider(e.key, e.value),
  ];
  @override
  Future<void> unblock(String userId) async => blockedIds.remove(userId);
  @override
  Future<void> report({
    required String userId,
    required String groupId,
    required ReportReason reason,
    String details = '',
  }) async {
    if (offline) throw Exception('offline');
    reports.add((userId, groupId, reason, details));
  }
}

void main() {
  late AppDatabase db;
  late _Auth auth;
  late ProviderContainer container;

  Future<void> ride(String id, String? user) async {
    final now = DateTime.utc(2026, 12, 19);
    await db
        .into(db.localRides)
        .insert(
          LocalRidesCompanion.insert(
            id: id,
            status: RideStatus.finished,
            startedAt: now,
            updatedAt: now,
            userId: Value(user),
          ),
        );
    await db
        .into(db.localPoints)
        .insert(
          LocalPointsCompanion.insert(
            id: 'p-$id',
            rideId: id,
            recordedAt: now,
            lat: 12.97,
            lng: 77.59,
            accuracyM: 5,
            source: 'phone',
          ),
        );
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    auth = _Auth();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authRepositoryProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
  });

  test("deleting the account keeps another rider's rides", () async {
    await ride('mine', 'me');
    await ride('unclaimed', null);
    await ride('theirs', 'someone else');
    await container.read(accountControllerProvider).deleteAccount();

    expect(auth.calls, ['delete', 'forget']);
    expect((await db.select(db.localRides).get()).map((r) => r.id), ['theirs']);
    expect((await db.select(db.localPoints).get()).map((p) => p.id), [
      'p-theirs',
    ]);
  });

  test('without a server answer nothing is deleted or signed out', () async {
    await ride('mine', 'me');
    auth.offline = true;
    await expectLater(
      container.read(accountControllerProvider).deleteAccount(),
      throwsException,
    );
    expect(auth.calls, isEmpty);
    expect(await db.select(db.localRides).get(), hasLength(1));
    expect(await db.select(db.localPoints).get(), hasLength(1));
  });

  Future<void> show(WidgetTester tester, Widget child, _Moderation mod) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authRepositoryProvider.overrideWithValue(auth),
            moderationRepositoryProvider.overrideWithValue(mod),
            currentUserIdProvider.overrideWithValue('me'),
            previewDataProvider.overrideWithValue(false),
          ],
          child: MaterialApp(theme: AppTheme.dark(), home: child),
        ),
      );

  testWidgets('the account goes only after typing DELETE', (tester) async {
    bool? result;
    await show(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              result = await showDeleteAccountDialog(context),
          child: const Text('open'),
        ),
      ),
      _Moderation(),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pump();
    expect(auth.calls, isEmpty);

    await tester.enterText(find.byType(TextField), 'delete');
    await tester.pump();
    auth.offline = true;
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.textContaining("That didn't work"), findsOneWidget);
    expect(auth.calls, isEmpty);

    auth.offline = false;
    await tester.tap(find.text('Delete account'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(auth.calls, ['delete', 'forget']);
    expect(result, isTrue);
  });

  testWidgets('a report needs a reason and survives being offline', (
    tester,
  ) async {
    final mod = _Moderation()..offline = true;
    await show(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showReportSheet(
              context,
              userId: 'p3',
              groupId: 'g',
              name: 'Kiran Das',
            ),
            child: const Text('open'),
          ),
        ),
      ),
      mod,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final send = find.text('Send report');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pump();
    expect(find.textContaining("Couldn't send"), findsNothing);

    await tester.ensureVisible(find.text('Offensive name'));
    await tester.tap(find.text('Offensive name'));
    await tester.enterText(find.byType(TextField), 'Rude');
    await tester.pump();
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.textContaining("Couldn't send"), findsOneWidget);

    mod.offline = false;
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(mod.reports, [('p3', 'g', ReportReason.name, 'Rude')]);
    expect(send, findsNothing);
  });

  testWidgets('only the store review account is asked for a password', (
    tester,
  ) async {
    await show(tester, const LoginScreen(), _Moderation());
    await tester.enterText(find.byType(TextFormField), 'rider@example.com');
    await tester.pump();
    expect(find.text('Password'), findsNothing);
    expect(find.text('Send code'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), Links.reviewAccount);
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'secret');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(auth.calls, ['${Links.reviewAccount}/secret']);
  });

  test('a failed load is tried twice more, an expired session not', () {
    expect(retryLoad(1, Exception('offline')), isNotNull);
    expect(retryLoad(2, Exception('offline')), isNull);
    expect(retryLoad(0, AuthRetryableFetchException()), isNull);
  });

  testWidgets('without internet the privacy screen says so', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: retryLoad,
        overrides: [myProfileProvider.overrideWith(_NoProfile.new)],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const PrivacySettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('a blocked rider can be unblocked', (tester) async {
    await show(tester, const BlockedRidersScreen(), _Moderation());
    await tester.pumpAndSettle();
    expect(find.text('Kiran Das'), findsOneWidget);
    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();
    expect(find.text('Nobody blocked'), findsOneWidget);
  });

  testWidgets('a release shows no way to the unfinished discovery', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          previewDataProvider.overrideWithValue(false),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const GroupsScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Create a group'), findsOneWidget);
    expect(find.text('Nearby riders'), findsNothing);
    expect(find.text('Find riders on your route'), findsNothing);
  });
}

class _NoProfile extends MyProfileNotifier {
  @override
  Future<Profile?> build() async => throw Exception('offline');
}
