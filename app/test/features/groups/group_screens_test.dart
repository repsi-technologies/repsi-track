import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/core/routing/router.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/core/widgets/avatar.dart';
import 'package:repsi_track/core/widgets/map_view.dart';
import 'package:repsi_track/features/groups/application/group_live_controller.dart';
import 'package:repsi_track/features/groups/application/groups_providers.dart';
import 'package:repsi_track/features/groups/application/invite_links.dart';
import 'package:repsi_track/features/groups/data/groups_repository.dart';
import 'package:repsi_track/features/groups/domain/group_models.dart';
import 'package:repsi_track/features/groups/presentation/join_group_screen.dart';
import 'package:repsi_track/features/groups/presentation/live_group_screen.dart';
import 'package:repsi_track/features/groups/presentation/member_details_screen.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/tracking/application/ride_recorder.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';

class _Api implements GroupLiveApi {
  _Api(this.answer);
  GroupSnapshot? Function() answer;
  final news = StreamController<GroupNews>.broadcast();

  @override
  Future<GroupSnapshot?> snapshot(String groupId) async => answer();
  @override
  Stream<GroupNews> listen(String topic) => news.stream;
}

class _Repo extends Fake implements GroupsRepository {
  Object? error;
  final codes = <String>[];

  @override
  Future<String> join(String code) async {
    codes.add(code);
    if (error != null) throw error!;
    return 'g';
  }
}

class _Groups extends MyGroupsNotifier {
  @override
  Future<List<RideGroup>> build() async => const [
    RideGroup(
      id: 'g',
      name: 'Sunday Ride',
      inviteCode: '7K2M9QXP',
      isLeader: true,
      isActive: true,
    ),
  ];
}

class _Recorder extends RideRecorder {
  @override
  RecorderState build() => const RecorderState(
    phase: RecorderPhase.recording,
    rideId: 'r',
    lastFix: GeoPoint(12.97, 77.59),
  );
}

void main() {
  var now = DateTime.utc(2026, 12, 19, 8);
  late _Repo repo;
  late StreamController<Uri> links;
  late ProviderContainer c;
  late GoRouter router;

  setUp(() {
    now = DateTime.utc(2026, 12, 19, 8);
    repo = _Repo();
    links = StreamController<Uri>.broadcast();
  });

  GroupMember member(
    String id,
    String name, {
    MemberStatus status = MemberStatus.active,
    double? lat,
  }) => GroupMember(
    userId: id,
    name: name,
    status: status,
    isLeader: id == 'a',
    lastSeen: now,
    stamp: now,
    lastFixAt: now,
    position: lat == null ? null : GeoPoint(lat, 77.59),
    speedMps: lat == null ? null : 5,
  );

  Future<_Api> open(
    WidgetTester t,
    String at,
    GroupSnapshot? Function() answer, {
    bool riding = true,
  }) async {
    t.view.physicalSize = const Size(412, 915);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api(answer);
    router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(path: Routes.home, builder: (_, _) => const Text('HOME')),
        GoRoute(path: Routes.login, builder: (_, _) => const Text('LOGIN')),
        GoRoute(
          path: '/group/:id',
          builder: (_, s) => LiveGroupScreen(groupId: s.pathParameters['id']!),
        ),
        GoRoute(
          path: '/group/:id/member/:m',
          builder: (_, s) => MemberDetailsScreen(
            groupId: s.pathParameters['id']!,
            memberId: s.pathParameters['m']!,
          ),
        ),
        GoRoute(
          path: '/join/:code',
          builder: (_, s) => JoinGroupScreen(code: s.pathParameters['code']!),
        ),
      ],
    );
    c = ProviderContainer(
      overrides: [
        routerProvider.overrideWithValue(router),
        openedLinksProvider.overrideWithValue(links.stream),
        groupLiveApiProvider.overrideWithValue(api),
        groupsRepositoryProvider.overrideWithValue(repo),
        myGroupsProvider.overrideWith(_Groups.new),
        mapTilesEnabledProvider.overrideWithValue(false),
        previewDataProvider.overrideWithValue(false),
        supabaseClientProvider.overrideWithValue(null),
        currentUserIdProvider.overrideWithValue('a'),
        clockProvider.overrideWithValue(() => now),
        networkStatusProvider.overrideWith((ref) => const Stream.empty()),
        if (riding) rideRecorderProvider.overrideWith(_Recorder.new),
        if (!riding) rideRecorderProvider.overrideWith(_Idle.new),
      ],
    );
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: Consumer(
          builder: (context, ref, _) {
            ref.listen(pendingInviteProvider, (_, code) {
              if (code != null) openPendingInvite(ref);
            });
            return MaterialApp.router(
              theme: AppTheme.dark(),
              routerConfig: router,
            );
          },
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    return api;
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    c.dispose();
    router.dispose();
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('riders are on the map, then one loses signal', (t) async {
    await open(
      t,
      '/group/g',
      () => GroupSnapshot(
        topic: 'group:g:0',
        members: [
          member('a', 'Asha'),
          member('b', 'Ben', lat: 12.973),
          member('d', 'Dev', status: MemberStatus.idle),
        ],
      ),
    );
    expect(find.text('Sunday Ride'), findsOneWidget);
    expect(find.text('2 of 3 riding now'), findsOneWidget);
    expect(find.byType(RepsiMap), findsOneWidget);
    expect(find.text('Riding, 334 m away'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Not riding'), findsOneWidget);

    // Ben's phone goes quiet; nobody tells us.
    final api = c.read(groupLiveApiProvider)! as _Api;
    final frozen = api.answer();
    api.answer = () => frozen;
    now = now.add(const Duration(seconds: 90));
    await t.pump(GroupLiveController.lookAgain);
    expect(find.text('Offline, 334 m away, seen 1 min ago'), findsOneWidget);
    expect(find.text('1 of 3 riding now'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is RiderAvatar && w.name == 'Ben'),
      findsNWidgets(2),
      reason: 'still in the list and at the last place on the map',
    );
    await close(t);
  });

  testWidgets('nobody rides: a list instead of an empty map', (t) async {
    await open(
      t,
      '/group/g',
      () => GroupSnapshot(
        topic: 'group:g:0',
        members: [
          member('a', 'Asha', status: MemberStatus.idle),
          member('b', 'Ben', status: MemberStatus.finished),
        ],
      ),
      riding: false,
    );
    expect(find.byType(RepsiMap), findsNothing);
    expect(find.textContaining('Nobody is riding now'), findsOneWidget);
    expect(find.text('Finished'), findsOneWidget);
    await close(t);
  });

  testWidgets('out of the group, no connection: says which', (t) async {
    await open(t, '/group/g', () => null);
    expect(find.text('Not in this group'), findsOneWidget);
    await close(t);

    await open(t, '/group/g', () => throw TimeoutException('no answer'));
    expect(find.text('The group can\'t be reached'), findsOneWidget);
    await close(t);
  });

  testWidgets('an invite link asks before joining', (t) async {
    await open(
      t,
      Routes.home,
      () => GroupSnapshot(topic: 't', members: [member('a', 'Asha')]),
    );
    links.add(Uri.parse('https://track.repsi.app/g/#7K2M9QXP'));
    await t.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.text('7K2M9QXP'), findsOneWidget);
    expect(repo.codes, isEmpty);
    expect(find.textContaining('your groups see where you are'), findsOne);

    repo.error = const NoSuchGroup();
    await t.tap(find.text('Join'));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('No active group with that code.'), findsOneWidget);

    repo.error = null;
    await t.tap(find.text('Join'));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(seconds: 1));
    expect(repo.codes, ['7K2M9QXP', '7K2M9QXP']);
    expect(find.text('Sunday Ride'), findsOneWidget);
    await close(t);
  });

  testWidgets('an invite opened before signing in waits', (t) async {
    await open(t, Routes.login, () => null);
    links.add(Uri.parse('app.repsi.track://join/7K2M9QXP'));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('LOGIN'), findsOneWidget);
    expect(c.read(pendingInviteProvider), '7K2M9QXP');
    await close(t);
  });
}

class _Idle extends RideRecorder {
  @override
  RecorderState build() => RecorderState.idle;
}
