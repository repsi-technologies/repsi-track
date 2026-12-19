import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/features/groups/application/group_live_controller.dart';
import 'package:repsi_track/features/groups/domain/group_models.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/tracking/application/ride_recorder.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';

final t0 = DateTime.utc(2026, 12, 19, 8);

/// Stands in for the server: one group, its channel, and a switch for the
/// connection.
class FakeGroup implements GroupLiveApi {
  FakeGroup(this.clock);
  final DateTime Function() clock;
  bool reachable = true;
  bool member = true;
  int epoch = 0;
  int snapshots = 0;
  final people = <String, GroupMember>{};
  final channels = <String, StreamController<GroupNews>>{};
  final closed = <String>[];

  /// Every channel asked for. While [refuse] is on, the server turns them
  /// down: said once, and the Realtime library doesn't try again.
  int opened = 0;
  bool refuse = false;

  /// Holds back the next answer, to let news overtake it.
  Completer<void>? hold;

  String get topic => 'group:g:$epoch';

  @override
  Future<GroupSnapshot?> snapshot(String groupId) async {
    snapshots++;
    if (!reachable) throw TimeoutException('no answer');
    final answer = member
        ? GroupSnapshot(topic: topic, members: people.values.toList())
        : null;
    await hold?.future;
    return answer;
  }

  @override
  Stream<GroupNews> listen(String topic) {
    final c = channels[topic] = StreamController<GroupNews>(
      onCancel: () async {
        channels.remove(topic);
        closed.add(topic);
      },
    );
    opened++;
    if (refuse) c.add(const GroupListening(false));
    return c.stream;
  }

  void tell(GroupNews news) => channels[topic]?.add(news);

  GroupMember at(String id, double lat, {MemberStatus? status}) => GroupMember(
    userId: id,
    name: '',
    status: status ?? MemberStatus.active,
    isLeader: false,
    lastSeen: clock(),
    stamp: clock(),
    lastFixAt: clock(),
    position: GeoPoint(lat, 77.59),
  );

  void seat(String id, String name, double lat) => people[id] = GroupMember(
    userId: id,
    name: name,
    status: MemberStatus.idle,
    isLeader: id == 'a',
    lastSeen: clock(),
    stamp: clock(),
  ).updatedBy(at(id, lat));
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
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Runs [body] with a fake clock, the group open on screen.
  void run(
    void Function(
      FakeAsync time,
      FakeGroup server,
      ProviderContainer c,
      StreamController<NetworkStatus> net,
    )
    body,
  ) => fakeAsync((time) {
    DateTime now() => t0.add(time.elapsed);
    final server = FakeGroup(now)
      ..seat('a', 'Asha', 12.97)
      ..seat('b', 'Ben', 12.98);
    final net = StreamController<NetworkStatus>.broadcast();
    final c = ProviderContainer(
      overrides: [
        groupLiveApiProvider.overrideWithValue(server),
        supabaseClientProvider.overrideWithValue(null),
        currentUserIdProvider.overrideWithValue('a'),
        clockProvider.overrideWithValue(now),
        networkStatusProvider.overrideWith((ref) => net.stream),
        rideRecorderProvider.overrideWith(_Recorder.new),
      ],
    );
    c.listen(groupMembersProvider('g'), (_, _) {});
    time.flushMicrotasks();
    body(time, server, c, net);
    c.dispose();
    time.flushMicrotasks();
    expect(server.channels, isEmpty, reason: 'channel closed with the map');
    expect(time.pendingTimers, isEmpty, reason: 'timers stopped with the map');
  });

  GroupMember ben(ProviderContainer c) =>
      c.read(groupMembersProvider('g')).firstWhere((m) => m.userId == 'b');
  GroupLive live(ProviderContainer c) => c.read(groupLiveProvider('g'));

  test('shows everyone, then each move as it happens', () {
    run((time, server, c, net) {
      expect(ben(c).position, const GeoPoint(12.98, 77.59));
      server.tell(const GroupListening(true));
      time.flushMicrotasks();
      expect(live(c).listening, isTrue);

      time.elapse(const Duration(seconds: 4));
      server.tell(GroupMoved(server.at('b', 12.99)));
      time.flushMicrotasks();
      expect(ben(c).position, const GeoPoint(12.99, 77.59));
      expect(ben(c).name, 'Ben', reason: 'the message carries no name');
    });
  });

  test('this phone knows its own place best', () {
    run((time, server, c, net) {
      final me = c.read(groupMembersProvider('g')).first;
      expect(me.isMe, isTrue);
      expect(me.position, const GeoPoint(12.97, 77.59));
      time.elapse(const Duration(minutes: 5));
      expect(
        c.read(groupMembersProvider('g')).first.status,
        MemberStatus.active,
        reason: 'I am not offline to myself',
      );
    });
  });

  test('a silent member turns offline without any news, and comes back', () {
    run((time, server, c, net) {
      server.tell(const GroupListening(true));
      time.elapse(const Duration(seconds: 70));
      expect(ben(c).status, MemberStatus.offline);
      expect(ben(c).position, isNotNull);
      expect(c.read(groupMembersProvider('g')), hasLength(2));

      server.tell(GroupMoved(server.at('b', 12.985)));
      time.flushMicrotasks();
      expect(ben(c).status, MemberStatus.active);
    });
  });

  test('old news never replaces newer', () {
    run((time, server, c, net) {
      final late = server.at('b', 12.981);
      time.elapse(const Duration(seconds: 4));
      server.tell(GroupMoved(server.at('b', 12.99)));
      server.tell(GroupMoved(late));
      time.flushMicrotasks();
      expect(ben(c).position, const GeoPoint(12.99, 77.59));

      // A snapshot that was overtaken on the way.
      final hold = server.hold = Completer<void>();
      c.read(groupLiveProvider('g').notifier).refresh();
      time.elapse(const Duration(seconds: 2));
      server.tell(GroupMoved(server.at('b', 13)));
      time.flushMicrotasks();
      hold.complete();
      time.flushMicrotasks();
      expect(ben(c).position, const GeoPoint(13, 77.59));
    });
  });

  test('my phone loses the internet: says so, then catches up at once', () {
    run((time, server, c, net) {
      server.tell(const GroupListening(true));
      net.add(_online);
      time.flushMicrotasks();

      net.add(_offline);
      server.reachable = false;
      server.tell(const GroupListening(false));
      time.elapse(const Duration(seconds: 90));
      expect(live(c).unreachable, isTrue);
      expect(live(c).listening, isFalse);
      expect(ben(c).position, isNotNull, reason: 'last known place stays');

      server.reachable = true;
      server.seat('b', 'Ben', 13.01);
      net.add(_online);
      time.flushMicrotasks();
      expect(live(c).unreachable, isFalse);
      expect(ben(c).position, const GeoPoint(13.01, 77.59));
      expect(ben(c).status, MemberStatus.active);
    });
  });

  test('a channel the server refused is opened again, less and less often', () {
    run((time, server, c, net) {
      server.refuse = true;
      server.tell(const GroupListening(false));
      time.elapse(const Duration(seconds: 6));
      expect(server.opened, 2);
      time.elapse(const Duration(seconds: 6));
      expect(server.opened, 2, reason: 'waits longer each time');
      time.elapse(const Duration(minutes: 10));
      expect(server.opened, lessThan(25));

      server.refuse = false;
      time.elapse(const Duration(seconds: 31));
      final now = server.opened;
      server.tell(const GroupListening(true));
      time.elapse(const Duration(minutes: 2));
      expect(live(c).listening, isTrue);
      expect(server.opened, now, reason: 'a working channel is left alone');
    });
  });

  test('someone leaves: the list and the channel change', () {
    run((time, server, c, net) {
      server.seat('d', 'Dev', 12.99);
      c.read(groupLiveProvider('g').notifier).refresh();
      time.flushMicrotasks();
      expect(c.read(groupMembersProvider('g')), hasLength(3));

      final old = server.topic;
      server.people.remove('d');
      server.tell(const GroupChanged());
      server.epoch++;
      time.flushMicrotasks();
      expect(c.read(groupMembersProvider('g')), hasLength(2));
      expect(server.closed, [old]);
      expect(server.channels.keys, [server.topic]);
    });
  });

  test('news about someone new brings their name', () {
    run((time, server, c, net) {
      server.seat('d', 'Dev', 12.99);
      server.tell(GroupMoved(server.at('d', 12.99)));
      time.flushMicrotasks();
      expect(
        c.read(groupMembersProvider('g')).map((m) => m.name),
        contains('Dev'),
      );
    });
  });

  test('out of the group: nothing is left on the screen', () {
    run((time, server, c, net) {
      server.member = false;
      server.tell(const GroupListening(false));
      time.elapse(const Duration(seconds: 30));
      expect(live(c).notMember, isTrue);
      expect(c.read(groupMembersProvider('g')), isEmpty);
      expect(server.channels, isEmpty);
    });
  });

  test('in the background nothing is asked or heard', () {
    run((time, server, c, net) {
      final binding = TestWidgetsFlutterBinding.instance;
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        binding.handleAppLifecycleStateChanged(s);
      }
      time.flushMicrotasks();
      final asked = server.snapshots;
      expect(server.channels, isEmpty);
      time.elapse(const Duration(minutes: 5));
      expect(server.snapshots, asked);

      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(s);
      }
      time.flushMicrotasks();
      expect(server.snapshots, asked + 1);
      expect(server.channels, hasLength(1));
    });
  });
}

const _online = NetworkStatus(
  kind: NetworkKind.mobile,
  internetReachable: true,
);
const _offline = NetworkStatus(
  kind: NetworkKind.none,
  internetReachable: false,
);
