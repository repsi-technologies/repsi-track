import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../../core/utils/geo.dart';
import '../../rides/application/network_status.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../data/supabase_group_live_api.dart';
import '../domain/group_models.dart';
import 'groups_providers.dart';

final _log = Logger('group_live');

/// Null without a backend.
final groupLiveApiProvider = Provider<GroupLiveApi?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null
      ? null
      : SupabaseGroupLiveApi(client, ref.watch(clockProvider));
});

class GroupLive {
  const GroupLive({
    this.members = const [],
    this.loaded = false,
    this.listening = false,
    this.notMember = false,
    this.unreachable = false,
  });

  /// As last heard. Screens use [groupMembersProvider], which also tells who
  /// has gone silent since.
  final List<GroupMember> members;

  /// False until the first answer.
  final bool loaded;

  /// Changes arrive as they happen. Otherwise a new picture comes every
  /// [GroupLiveController.refreshEvery].
  final bool listening;

  /// The rider left, or the group closed.
  final bool notMember;

  /// The last request failed: [members] may be out of date.
  final bool unreachable;

  GroupLive copyWith({
    List<GroupMember>? members,
    bool? loaded,
    bool? listening,
    bool? notMember,
    bool? unreachable,
  }) => GroupLive(
    members: members ?? this.members,
    loaded: loaded ?? this.loaded,
    listening: listening ?? this.listening,
    notMember: notMember ?? this.notMember,
    unreachable: unreachable ?? this.unreachable,
  );
}

/// Follows one group while a map shows it (ADR-021). A snapshot gives the
/// whole picture and the channel's name; the channel gives each change. The
/// snapshot is repeated when the channel (re)opens, when someone joins, leaves
/// or finishes, when the app or the network comes back, and every 30 s in case
/// a message got lost. With the app in the background nothing is asked or
/// heard; the rider's own uploads are the sync worker's job and go on.
final groupLiveProvider = NotifierProvider.autoDispose
    .family<GroupLiveController, GroupLive, String>(GroupLiveController.new);

class GroupLiveController extends Notifier<GroupLive> {
  GroupLiveController(this.groupId);
  final String groupId;

  static const refreshEvery = Duration(seconds: 30);

  /// How often silence is looked at again.
  static const lookAgain = Duration(seconds: 5);

  GroupLiveApi? _api;
  Timer? _refreshTimer;
  Timer? _clock;
  StreamSubscription<GroupNews>? _channel;
  String? _topic;

  /// The Realtime library brings a channel back after a lost connection, but
  /// not one the server refused, as it does with an expired sign-in or while
  /// it is still starting up. So a channel that stays down is opened anew.
  Timer? _reopenTimer;
  bool _reopen = false;
  int _timesDown = 0;
  Future<void>? _running;
  bool _again = false;
  bool _awake = true;

  @override
  GroupLive build() {
    _api = ref.watch(groupLiveApiProvider);
    // Another account must not inherit this one's picture.
    final userId = ref.watch(currentUserIdProvider);
    if (_api == null || userId == null) return const GroupLive(loaded: true);

    final lifecycle = AppLifecycleListener(onShow: _wake, onHide: _sleep);
    ref.onDispose(() {
      lifecycle.dispose();
      _stop();
    });
    ref.listen(networkStatusProvider, (prev, next) {
      if (next.value?.online == true && prev?.value?.online == false) {
        refresh();
      }
    });
    Future.microtask(_wake);
    return const GroupLive();
  }

  void _wake() {
    if (!ref.mounted) return;
    _awake = true;
    _refreshTimer ??= Timer.periodic(refreshEvery, (_) => refresh());
    _clock ??= Timer.periodic(lookAgain, (_) => state = state.copyWith());
    refresh();
  }

  void _sleep() {
    _awake = false;
    _stop();
    if (ref.mounted) state = state.copyWith(listening: false);
  }

  void _stop() {
    _refreshTimer?.cancel();
    _clock?.cancel();
    _refreshTimer = _clock = null;
    _unlisten();
  }

  void _unlisten() {
    unawaited(_channel?.cancel());
    _channel = null;
    _topic = null;
    _reopenTimer?.cancel();
    _reopenTimer = null;
    _reopen = false;
  }

  /// Asks for the whole picture. One request at a time; news that arrives
  /// meanwhile leads to one more.
  Future<void> refresh() {
    _again = true;
    return _running ??= _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    while (_again && _awake && ref.mounted) {
      _again = false;
      try {
        final now = await _api!.snapshot(groupId);
        if (!ref.mounted || !_awake) return;
        if (now == null) {
          _unlisten();
          state = const GroupLive(loaded: true, notMember: true);
          return;
        }
        final known = {for (final m in state.members) m.userId: m};
        state = state.copyWith(
          loaded: true,
          notMember: false,
          unreachable: false,
          members: [
            // A change may have overtaken this answer on the way.
            for (final m in now.members)
              if (known[m.userId] case final k? when k.newerThan(m))
                m.updatedBy(k)
              else
                m,
          ],
        );
        _listen(now.topic);
      } catch (e) {
        if (!ref.mounted) return;
        _log.info('group not refreshed: ${e.runtimeType}');
        state = state.copyWith(loaded: true, unreachable: true);
      }
    }
  }

  void _listen(String topic) {
    if (topic == _topic && !_reopen) return;
    _unlisten();
    _topic = topic;
    if (state.listening) state = state.copyWith(listening: false);
    _channel = _api!.listen(topic).listen(_onNews);
  }

  void _onNews(GroupNews news) {
    if (!ref.mounted) return;
    switch (news) {
      case GroupListening(:final on):
        _watchChannel(on);
        if (on == state.listening) return;
        state = state.copyWith(listening: on);
        // Opened: catch up on what was missed. Lost: perhaps the channel has
        // a new name, or the rider is out of the group.
        refresh();
      case GroupChanged():
        refresh();
      case GroupMoved(:final member):
        final i = state.members.indexWhere((m) => m.userId == member.userId);
        if (i < 0) {
          refresh();
          return;
        }
        final known = state.members[i];
        if (known.newerThan(member)) return;
        state = state.copyWith(
          members: [...state.members]..[i] = known.updatedBy(member),
        );
    }
  }

  /// Down for 5 s, then 10, 20 and every 30 s: ask again and open it anew.
  void _watchChannel(bool up) {
    if (up) {
      _reopenTimer?.cancel();
      _reopenTimer = null;
      _reopen = false;
      _timesDown = 0;
    } else {
      _reopenTimer ??= Timer(
        Duration(seconds: min(30, 5 << min(_timesDown++, 3))),
        () {
          _reopenTimer = null;
          _reopen = true;
          refresh();
        },
      );
    }
  }
}

/// Where this rider is while riding, for "350 m away".
final _myRideProvider = Provider.autoDispose(
  (ref) => ref.watch(
    rideRecorderProvider.select(
      (r) => r.active
          ? (
              at: r.lastFix,
              phase: r.phase,
              speed: r.speedMps,
              distance: r.distanceM,
            )
          : null,
    ),
  ),
);

/// The members of a group now: this rider first, then who is riding (nearest
/// first), then the rest.
final groupMembersProvider = Provider.autoDispose
    .family<List<GroupMember>, String>((ref, groupId) {
      if (groupId == previewGroupId) {
        return ref.watch(previewLiveMembersProvider);
      }
      final now = ref.watch(clockProvider)();
      final myId = ref.watch(currentUserIdProvider);
      final ride = ref.watch(_myRideProvider);
      final members = [
        for (final m in ref.watch(groupLiveProvider(groupId)).members)
          if (m.userId != myId)
            m.at(now)
          else
            // This phone knows its own ride better than the server does.
            GroupMember(
              userId: m.userId,
              name: m.name,
              isLeader: m.isLeader,
              isMe: true,
              status: ride == null
                  ? (m.status == MemberStatus.finished
                        ? MemberStatus.finished
                        : MemberStatus.idle)
                  : ride.phase == RecorderPhase.paused
                  ? MemberStatus.paused
                  : MemberStatus.active,
              lastSeen: now,
              position: ride?.at,
              speedMps: ride?.speed,
              rideDistanceM: ride?.distance,
            ),
      ];
      return sortMembers(members, ride?.at);
    });

@visibleForTesting
List<GroupMember> sortMembers(List<GroupMember> members, GeoPoint? me) {
  int rank(GroupMember m) => m.isMe
      ? 0
      : m.isOnline
      ? 1
      : m.status == MemberStatus.offline
      ? 2
      : 3;
  return [...members]..sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    final byDistance = (metresBetween(me, a.position) ?? double.infinity)
        .compareTo(metresBetween(me, b.position) ?? double.infinity);
    return byDistance != 0 ? byDistance : a.name.compareTo(b.name);
  });
}

/// Straight line between two places; null if one is unknown.
double? metresBetween(GeoPoint? a, GeoPoint? b) =>
    a == null || b == null ? null : haversineM(a.lat, a.lng, b.lat, b.lng);

/// Everyone else in the rider's groups who is out riding, for the ride
/// screen. Nearly always one group; more than [maxGroups] isn't worth the
/// data on a phone in the rain.
final ridingWithProvider = Provider.autoDispose<List<GroupMember>>((ref) {
  const maxGroups = 3;
  final groups = ref.watch(myGroupsProvider).value ?? const [];
  final others = <String, GroupMember>{};
  for (final g in groups.where((g) => g.isActive).take(maxGroups)) {
    for (final m in ref.watch(groupMembersProvider(g.id))) {
      if (!m.isMe && (m.isOnline || m.status == MemberStatus.offline)) {
        others.putIfAbsent(m.userId, () => m);
      }
    }
  }
  return others.values.toList();
});
