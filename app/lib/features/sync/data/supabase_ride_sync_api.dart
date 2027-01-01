import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/sync_models.dart';

/// [RideSyncApi] over the `sync_ride` Postgres function (ADR-014). Runs
/// with the signed-in user's JWT; the function checks ownership itself.
class SupabaseRideSyncApi implements RideSyncApi {
  SupabaseRideSyncApi(this._client);
  final SupabaseClient _client;

  static const timeout = Duration(seconds: 30);

  @override
  Future<SyncAck> upload(
    Map<String, Object?> ride,
    List<Map<String, Object?>> points,
  ) async {
    final res = await _client
        .rpc<dynamic>('sync_ride', params: {'p_ride': ride, 'p_points': points})
        .timeout(timeout);
    final map = res as Map<String, dynamic>;
    Set<String> ids(String key) => {
      for (final id in (map[key] as List<dynamic>? ?? const [])) id as String,
    };
    return SyncAck(
      acked: ids('acked'),
      rejected: ids('rejected'),
      followed: map['followed'] as bool?,
      signals: [
        for (final s in map['signals'] as List<dynamic>? ?? const [])
          if (s is Map<String, dynamic>) s,
      ],
    );
  }
}
