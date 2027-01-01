import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/live_share.dart';

/// [ShareApi] over the `save_share` and `stop_share` Postgres functions
/// (docs/06), with the signed-in rider's own rights.
class SupabaseShareApi implements ShareApi {
  SupabaseShareApi(this._client);
  final SupabaseClient _client;

  static const timeout = Duration(seconds: 15);

  @override
  Future<void> save(LiveShare share, {required int minutes}) async {
    final o = share.options;
    final params = {
      'p_id': share.id,
      'p_token_hash': share.tokenHash,
      'p_ride_id': share.rideId,
      'p_minutes': minutes,
      'p_ends_with_ride': o.length == ShareLength.ride,
      'p_show_name': o.showName,
      'p_show_speed': o.showNumbers,
      'p_show_route': o.showRoute,
    };
    Future<void> send(Map<String, Object?> p) =>
        _client.rpc<void>('save_share', params: p).timeout(timeout);
    try {
      try {
        await send({...params, 'p_show_arrival': o.showArrival});
      } on PostgrestException catch (e) {
        // A server from before arrival times: the link works without them.
        if (e.code != 'PGRST202') rethrow;
        await send(params);
      }
    } on PostgrestException catch (e) {
      if (e.message.contains('ride_not_uploaded')) {
        throw const RideNotUploaded();
      }
      rethrow;
    }
  }

  @override
  Future<void> stop(String id) =>
      _client.rpc<void>('stop_share', params: {'p_id': id}).timeout(timeout);
}
