import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/groups/application/auto_join_controller.dart';
import 'package:repsi_track/features/groups/application/groups_providers.dart';
import 'package:repsi_track/features/groups/data/groups_repository.dart';
import 'package:repsi_track/features/groups/domain/group_models.dart';
import 'package:repsi_track/features/profile/application/profile_providers.dart';
import 'package:repsi_track/features/profile/domain/profile.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/tracking/application/ride_recorder.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';

class _Recorder extends RideRecorder {
  _Recorder(this.initial);
  final RecorderState initial;

  @override
  RecorderState build() => initial;

  void set(RecorderState s) => state = s;
}

class _Profile extends MyProfileNotifier {
  _Profile(this.profile);
  final Profile profile;

  @override
  Future<Profile?> build() async => profile;
}

class _Groups extends MyGroupsNotifier {
  @override
  Future<List<RideGroup>> build() async => const [];
}

class _Repo extends Fake implements GroupsRepository {
  final answers = <AutoJoined?>[];
  final calls = <String>[];
  final left = <String>[];
  Object? error;

  @override
  Future<AutoJoined?> autoJoinNearby(String rideId) async {
    calls.add(rideId);
    if (error != null) throw error!;
    return answers.isEmpty ? null : answers.removeAt(0);
  }

  @override
  Future<void> leave(String groupId) async => left.add(groupId);
}

const _recording = RecorderState(phase: RecorderPhase.recording, rideId: 'r1');
const _ben = AutoJoined(groupId: 'g1', groupName: 'Ben & Asha ride');

Profile _me({bool autoJoin = true}) => Profile(
  id: 'me',
  displayName: 'Asha',
  discoveryEnabled: true,
  autoJoinNearby: autoJoin,
);

Future<(ProviderContainer, _Repo, _Recorder)> _boot({
  RecorderState ride = _recording,
  bool autoJoin = true,
  bool online = true,
}) async {
  final repo = _Repo();
  final recorder = _Recorder(ride);
  final c = ProviderContainer(
    overrides: [
      rideRecorderProvider.overrideWith(() => recorder),
      myProfileProvider.overrideWith(() => _Profile(_me(autoJoin: autoJoin))),
      myGroupsProvider.overrideWith(_Groups.new),
      groupsRepositoryProvider.overrideWithValue(repo),
      networkStatusProvider.overrideWith(
        (ref) => Stream.value(
          NetworkStatus(
            kind: online ? NetworkKind.wifi : NetworkKind.none,
            internetReachable: online,
          ),
        ),
      ),
    ],
  );
  c.listen(autoJoinProvider, (_, _) {});
  c.listen(networkStatusProvider, (_, _) {});
  await c.read(myProfileProvider.future);
  await c.read(networkStatusProvider.future);
  return (c, repo, recorder);
}

void main() {
  test(
    'announces the group the server put the rider in; one tap leaves it',
    () async {
      final (c, repo, _) = await _boot();
      addTearDown(c.dispose);
      repo.answers.add(_ben);

      await c.read(autoJoinProvider.notifier).check();
      expect(repo.calls, ['r1']);
      expect(c.read(autoJoinProvider)?.groupName, 'Ben & Asha ride');

      await c.read(autoJoinProvider.notifier).leave();
      expect(repo.left, ['g1']);
      expect(c.read(autoJoinProvider), isNull);
    },
  );

  test('no match keeps quiet', () async {
    final (c, repo, _) = await _boot();
    addTearDown(c.dispose);

    await c.read(autoJoinProvider.notifier).check();
    expect(repo.calls, ['r1']);
    expect(c.read(autoJoinProvider), isNull);
  });

  test('never asks the server for riders who did not opt in', () async {
    final (c, repo, _) = await _boot(autoJoin: false);
    addTearDown(c.dispose);

    await c.read(autoJoinProvider.notifier).check();
    expect(repo.calls, isEmpty);
  });

  test('does not ask while the ride is paused', () async {
    final (c, repo, _) = await _boot(
      ride: const RecorderState(phase: RecorderPhase.paused, rideId: 'r1'),
    );
    addTearDown(c.dispose);

    await c.read(autoJoinProvider.notifier).check();
    expect(repo.calls, isEmpty);
  });

  test('skips the round trip when offline', () async {
    final (c, repo, _) = await _boot(online: false);
    addTearDown(c.dispose);

    await c.read(autoJoinProvider.notifier).check();
    expect(repo.calls, isEmpty);
  });

  test('a failed check is retried next tick, not shown', () async {
    final (c, repo, _) = await _boot();
    addTearDown(c.dispose);
    repo.error = Exception('network down');

    await c.read(autoJoinProvider.notifier).check();
    expect(repo.calls, ['r1']);
    expect(c.read(autoJoinProvider), isNull);
  });

  testWidgets('polls every 30 s while recording, stops when paused', (
    tester,
  ) async {
    final (c, repo, recorder) = await _boot();

    await tester.pump(const Duration(seconds: 61));
    expect(repo.calls, ['r1', 'r1']);

    recorder.set(
      const RecorderState(phase: RecorderPhase.paused, rideId: 'r1'),
    );
    await tester.pump(const Duration(seconds: 90));
    expect(repo.calls, hasLength(2));

    recorder.set(_recording);
    await tester.pump(const Duration(seconds: 31));
    expect(repo.calls, hasLength(3));
    c.dispose(); // cancels the poll before the fake clock checks for timers
  });

  testWidgets('the notice ends with the ride', (tester) async {
    final (c, repo, recorder) = await _boot();
    addTearDown(c.dispose);
    repo.answers.add(_ben);

    await c.read(autoJoinProvider.notifier).check();
    expect(c.read(autoJoinProvider), isNotNull);

    recorder.set(RecorderState.idle);
    await tester.pump();
    expect(c.read(autoJoinProvider), isNull);
    await tester.pump(const Duration(minutes: 2));
    expect(repo.calls, hasLength(1));
  });
}
