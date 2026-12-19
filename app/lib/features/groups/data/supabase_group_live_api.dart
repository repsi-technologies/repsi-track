import 'dart:async';

import 'package:logging/logging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/geo_point.dart';
import '../domain/group_models.dart';

final _log = Logger('group_live');

/// Live places of a group (ADR-021): the `group_live` function for the whole
/// picture, and a private Realtime channel, which the server opens to current
/// members only, for every change after it.
class SupabaseGroupLiveApi implements GroupLiveApi {
  SupabaseGroupLiveApi(this._client, this._now);
  final SupabaseClient _client;
  final DateTime Function() _now;

  static const timeout = Duration(seconds: 15);

  @override
  Future<GroupSnapshot?> snapshot(String groupId) async {
    final res = await _client
        .rpc<dynamic>('group_live', params: {'p_group_id': groupId})
        .timeout(timeout);
    if (res == null) return null;
    final map = res as Map<String, dynamic>;
    return GroupSnapshot(
      topic: map['topic'] as String,
      members: [
        for (final m in (map['members'] as List<dynamic>? ?? const []))
          parseMember({
            ...m as Map<String, dynamic>,
            'now': map['now'],
          }, _now()),
      ],
    );
  }

  @override
  Stream<GroupNews> listen(String topic) {
    late final StreamController<GroupNews> out;
    RealtimeChannel? channel;

    void on(Map<String, dynamic> message, GroupNews Function(dynamic) parse) {
      if (out.isClosed) return;
      try {
        out.add(parse(message['payload']));
      } catch (e) {
        _log.warning('unreadable group message: ${e.runtimeType}');
      }
    }

    out = StreamController<GroupNews>(
      onListen: () {
        channel =
            _client.channel(
                topic,
                opts: const RealtimeChannelConfig(private: true),
              )
              ..onBroadcast(
                event: 'pos',
                callback: (m) => on(
                  m,
                  (p) => GroupMoved(
                    parseMember(p as Map<String, dynamic>, _now()),
                  ),
                ),
              )
              ..onBroadcast(
                event: 'member',
                callback: (m) => on(m, (_) => const GroupChanged()),
              )
              ..subscribe((status, error) {
                if (out.isClosed) return;
                if (error != null) _log.info('group channel: ${status.name}');
                // Comes back by itself after a lost connection, but not
                // when the server refused it: the controller sees to that.
                out.add(
                  GroupListening(status == RealtimeSubscribeStatus.subscribed),
                );
              });
      },
      onCancel: () async {
        final open = channel;
        channel = null;
        if (open != null) await _client.removeChannel(open);
      },
    );
    return out.stream;
  }

  /// Reads a member from either source. Times arrive on the server's clock
  /// and are moved to this phone's, which may be minutes off.
  static GroupMember parseMember(Map<String, dynamic> m, DateTime phoneNow) {
    DateTime? time(String key) =>
        m[key] == null ? null : DateTime.parse(m[key] as String).toUtc();
    double? number(String key) => (m[key] as num?)?.toDouble();

    final skew = phoneNow.difference(time('now') ?? phoneNow);
    final seen = time('seen')!;
    final lat = number('lat'), lng = number('lng');
    return GroupMember(
      userId: m['user_id'] as String,
      name: m['name'] as String? ?? '',
      status: MemberStatus.parse(m['status'] as String),
      isLeader: m['role'] == 'leader',
      lastSeen: seen.add(skew),
      stamp: seen,
      hidden: m['hidden'] as bool? ?? false,
      // Recorded by the member's phone, whose clock GPS keeps right.
      lastFixAt: time('t')?.add(skew),
      position: lat == null || lng == null ? null : GeoPoint(lat, lng),
      speedMps: number('spd'),
      headingDeg: number('hdg'),
      rideDistanceM: number('dist'),
    );
  }
}
