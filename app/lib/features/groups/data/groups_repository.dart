import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/group_models.dart';

/// Group membership via the security-definer RPCs in
/// supabase/migrations/20261217150828_security_and_rpc.sql.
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

  /// Returns the group id. Throws [NoSuchGroup] if the code opens none.
  Future<String> join(String inviteCode) async {
    final id = await _client.rpc<dynamic>(
      'join_group',
      params: {'p_invite_code': inviteCode.trim().toUpperCase()},
    );
    return id as String? ?? (throw const NoSuchGroup());
  }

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
}

class NoSuchGroup implements Exception {
  const NoSuchGroup();
}

String describeGroupError(Object e) {
  if (e is NoSuchGroup) return 'No active group with that code.';
  if (e is PostgrestException) {
    if (e.message.contains('rate_limited')) {
      return 'Too many tries. Wait a minute and try again.';
    }
    if (e.code == '23514') return 'Group name must be 2–40 characters.';
    return e.message;
  }
  return 'Could not reach REPSI. Check your connection and try again.';
}
