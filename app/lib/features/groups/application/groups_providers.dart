import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../../core/preview/sample_data.dart';
import '../../auth/application/auth_providers.dart';
import '../../rides/application/network_status.dart';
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
    // Opened without a network: fill in when it is back.
    ref.listen(networkStatusProvider, (prev, next) {
      if (next.value?.online == true && prev?.value?.online == false) {
        ref.invalidateSelf();
      }
    });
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

// ---------------------------------------------------------------------------
// Preview-only data: sample riders for development builds, and what discovery
// (Stage 8) will show.
// ---------------------------------------------------------------------------

/// Group id of the sample riders below.
const previewGroupId = 'preview';

/// Sample members with positions, for screens without a real group.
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
      rideDistanceM: 8060,
    ),
    GroupMember(
      userId: 'me',
      name: 'You',
      isMe: true,
      status: MemberStatus.active,
      isLeader: false,
      lastSeen: now,
      position: at(7),
      speedMps: 6.9,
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
      rideDistanceM: 7610,
    ),
    GroupMember(
      userId: 'p4',
      name: 'Meera Iyer',
      status: MemberStatus.offline,
      isLeader: false,
      lastSeen: now.subtract(const Duration(minutes: 3)),
      position: at(22),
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
