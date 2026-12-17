import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../../core/preview/sample_data.dart';
import '../../auth/application/auth_providers.dart';
import '../data/groups_repository.dart';
import '../domain/group_models.dart';

final groupsRepositoryProvider = Provider<GroupsRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : GroupsRepository(client);
});

/// Real: groups the rider belongs to (Supabase).
class MyGroupsNotifier extends AsyncNotifier<List<RideGroup>> {
  @override
  Future<List<RideGroup>> build() async {
    if (!ref.watch(isSignedInProvider)) return const [];
    return await ref.watch(groupsRepositoryProvider)?.myGroups() ?? const [];
  }

  Future<RideGroup> create(String name) async {
    final g = await ref.read(groupsRepositoryProvider)!.create(name);
    ref.invalidateSelf();
    return g;
  }

  Future<String> join(String code) async {
    final id = await ref.read(groupsRepositoryProvider)!.join(code);
    ref.invalidateSelf();
    return id;
  }

  Future<void> leave(String groupId) async {
    await ref.read(groupsRepositoryProvider)!.leave(groupId);
    ref.invalidateSelf();
  }
}

final myGroupsProvider =
    AsyncNotifierProvider<MyGroupsNotifier, List<RideGroup>>(
      MyGroupsNotifier.new,
    );

/// Real member directory for a group (names, roles, status).
final groupMembersProvider = FutureProvider.family<List<GroupMember>, String>((
  ref,
  groupId,
) async {
  return await ref.watch(groupsRepositoryProvider)?.members(groupId) ??
      const [];
});

// ---------------------------------------------------------------------------
// Preview-only data until live positions (Stage 6) and discovery (Stage 8).
// ---------------------------------------------------------------------------

/// Live members with positions. Dev preview until the live-update pipeline.
final previewLiveMembersProvider = Provider<List<GroupMember>>((ref) {
  if (!ref.watch(previewDataProvider)) return const [];
  final r = SampleData.liveRoute;
  final now = DateTime.now().toUtc();
  GeoPoint at(int back) => r[(r.length - 1 - back).clamp(0, r.length - 1)];
  return [
    GroupMember(
      userId: 'p1',
      name: 'Arjun Rao',
      status: MemberStatus.active,
      isLeader: true,
      lastSeen: now,
      position: at(0),
      speedMps: 7.4,
      distanceFromLeaderM: 0,
      rideDistanceM: 8240,
    ),
    GroupMember(
      userId: 'p2',
      name: 'Priya Nair',
      status: MemberStatus.active,
      isLeader: false,
      lastSeen: now.subtract(const Duration(seconds: 4)),
      position: at(4),
      speedMps: 7.1,
      distanceFromLeaderM: 180,
      rideDistanceM: 8060,
    ),
    GroupMember(
      userId: 'me',
      name: 'You',
      status: MemberStatus.active,
      isLeader: false,
      lastSeen: now,
      position: at(7),
      speedMps: 6.9,
      distanceFromLeaderM: 310,
      rideDistanceM: 7930,
    ),
    GroupMember(
      userId: 'p3',
      name: 'Kiran Das',
      status: MemberStatus.paused,
      isLeader: false,
      lastSeen: now.subtract(const Duration(seconds: 40)),
      position: at(14),
      speedMps: 0,
      distanceFromLeaderM: 620,
      rideDistanceM: 7610,
    ),
    GroupMember(
      userId: 'p4',
      name: 'Meera Iyer',
      status: MemberStatus.offline,
      isLeader: false,
      lastSeen: now.subtract(const Duration(minutes: 3)),
      position: at(22),
      distanceFromLeaderM: 1040,
      rideDistanceM: 7180,
    ),
  ];
});

final previewNearbyRidersProvider = Provider<List<NearbyRider>>((ref) {
  if (!ref.watch(previewDataProvider)) return const [];
  return const [
    NearbyRider(
      firstName: 'Rahul',
      distanceBucket: '<100 m',
      direction: RelativeDirection.ahead,
      sameHeading: true,
      speedKmh: 24,
    ),
    NearbyRider(
      firstName: 'Sneha',
      distanceBucket: '~200 m',
      direction: RelativeDirection.behind,
      sameHeading: true,
      speedKmh: 22,
    ),
    NearbyRider(
      firstName: 'Vikram',
      distanceBucket: '~300 m',
      direction: RelativeDirection.ahead,
      sameHeading: true,
      speedKmh: 27,
    ),
    NearbyRider(
      firstName: 'Ananya',
      distanceBucket: '~300 m',
      direction: RelativeDirection.alongside,
      sameHeading: false,
      speedKmh: 19,
    ),
  ];
});

final previewSuggestionProvider = Provider<GroupSuggestion?>((ref) {
  final riders = ref
      .watch(previewNearbyRidersProvider)
      .where((r) => r.sameHeading)
      .toList();
  if (riders.isEmpty) return null;
  return GroupSuggestion(
    id: 'preview',
    riders: riders,
    routeHint: 'Heading north-east on MG Road',
    expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 3)),
  );
});
