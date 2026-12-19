import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/moderation.dart';

/// Blocking and reporting riders (ADR-023). The server only accepts riders
/// you have shared a group with.
class ModerationRepository {
  const ModerationRepository(this._client);
  final SupabaseClient _client;

  Future<void> block(String userId) =>
      _client.rpc<void>('block_rider', params: {'p_user_id': userId});

  Future<void> unblock(String userId) =>
      _client.from('blocks').delete().eq('blocked_id', userId);

  Future<List<BlockedRider>> blocked() async {
    final rows = await _client.rpc<List<dynamic>>('my_blocks');
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        BlockedRider(r['user_id'] as String, r['display_name'] as String),
    ];
  }

  Future<void> report({
    required String userId,
    required String groupId,
    required ReportReason reason,
    String details = '',
  }) => _client.rpc<void>(
    'report_rider',
    params: {
      'p_user_id': userId,
      'p_group_id': groupId,
      'p_reason': reason.label,
      'p_details': details,
    },
  );
}
