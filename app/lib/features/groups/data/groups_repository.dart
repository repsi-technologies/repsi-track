import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/group_models.dart';

/// Group membership via the security-definer RPCs in
/// supabase/migrations/20261217140100_security_and_rpc.sql.
class GroupsRepository {
  GroupsRepository(this._client);
  final SupabaseClient _client;

  String? get _uid => _client.auth.currentUser?.id;

  Future<List<RideGroup>> myGroups() async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await _client
        .from('group_members')
        .select('role, status, cycling_groups(id, name, invite_code, status)')
        .eq('user_id', uid)
        .neq('status', 'left')
        .order('joined_at', ascending: false);
    return [
      for (final r in rows)
        if (r['cycling_groups'] != null)
          RideGroup(
            id: r['cycling_groups']['id'] as String,
            name: r['cycling_groups']['name'] as String,
            inviteCode: r['cycling_groups']['invite_code'] as String,
            isLeader: r['role'] == 'leader',
            isActive: r['cycling_groups']['status'] == 'active',
          ),
    ];
  }

  Future<RideGroup> create(String name) async {
    final rows = await _client.rpc(
      'create_group',
      params: {'p_name': name.trim()},
    ) as List<dynamic>;
    final row = rows.first as Map<String, dynamic>;
    return RideGroup(
      id: row['group_id'] as String,
      name: name.trim(),
      inviteCode: row['invite_code'] as String,
      isLeader: true,
      isActive: true,
    );
  }

  /// Returns the group id. Throws [PostgrestException] code P0002 if unknown.
  Future<String> join(String inviteCode) async => await _client.rpc(
    'join_group',
    params: {'p_invite_code': inviteCode.trim().toUpperCase()},
  ) as String;

  Future<void> leave(String groupId) =>
      _client.rpc('leave_group', params: {'p_group_id': groupId});

  /// Opt-in auto-join (ADR-015): asks the server whether this ride now
  /// belongs to a nearby group on the same route. The server does all the
  /// matching and consent checks; null means nothing changed.
  Future<AutoJoined?> autoJoinNearby(String rideId) async {
    final rows = await _client.rpc(
      'auto_join_nearby',
      params: {'p_ride_id': rideId},
    ) as List<dynamic>;
    if (rows.isEmpty) return null;
    final r = rows.first as Map<String, dynamic>;
    return AutoJoined(
      groupId: r['group_id'] as String,
      groupName: r['group_name'] as String,
    );
  }

  Future<List<GroupMember>> members(String groupId) async {
    final rows = await _client.rpc(
      'group_member_profiles',
      params: {'p_group_id': groupId},
    ) as List<dynamic>;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        GroupMember(
          userId: r['user_id'] as String,
          name: r['display_name'] as String,
          status: MemberStatus.parse(r['status'] as String),
          isLeader: r['role'] == 'leader',
          lastSeen: DateTime.parse(r['last_seen_at'] as String),
        ),
    ];
  }
}

String describeGroupError(Object e) {
  if (e is PostgrestException) {
    if (e.code == 'P0002') return 'No active group with that code.';
    if (e.code == '23514') return 'Group name must be 2–40 characters.';
    return e.message;
  }
  return 'Could not reach REPSI. Check your connection and try again.';
}
