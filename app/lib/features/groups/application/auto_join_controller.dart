import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../profile/application/profile_providers.dart';
import '../../rides/application/network_status.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../domain/group_models.dart';
import 'groups_providers.dart';

final _log = Logger('auto_join');

/// Opt-in auto-join (ADR-015, docs/05 → Auto-join).
///
/// While a ride is recording and the rider has "Auto-join nearby groups" on,
/// asks the server every [period] whether the ride now belongs to a nearby
/// group. The server does the matching (same road, same direction, close,
/// everyone consented) on the points the sync worker uploads; this class only
/// polls, announces and offers the one-tap leave.
///
/// State: the group the rider was just put in, shown on the live ride screen
/// until they leave or the ride ends.
class AutoJoinController extends Notifier<AutoJoined?> {
  /// Matches the upload cadence: nothing new to match on in between.
  static const period = Duration(seconds: 30);

  Timer? _timer;
  bool _busy = false;

  @override
  AutoJoined? build() {
    // Rebuild (and forget the notice) only when a ride starts or ends.
    final rideId = ref.watch(
      rideRecorderProvider.select((s) => s.active ? s.rideId : null),
    );
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
    });
    if (rideId == null) return null;

    ref.listen(rideRecorderProvider.select((s) => s.phase), (_, _) => _arm());
    ref.listen(
      myProfileProvider.select((p) => p.value?.autoJoinNearby ?? false),
      (_, _) => _arm(),
    );
    _arm();
    return null;
  }

  bool get _wanted =>
      ref.read(rideRecorderProvider).phase == RecorderPhase.recording &&
      (ref.read(myProfileProvider).value?.autoJoinNearby ?? false);

  void _arm() {
    if (_wanted) {
      _timer ??= Timer.periodic(period, (_) => check());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// One round trip to the server. Best effort: failures wait for the next tick.
  @visibleForTesting
  Future<void> check() async {
    final rideId = ref.read(rideRecorderProvider).rideId;
    final repo = ref.read(groupsRepositoryProvider);
    if (_busy || rideId == null || repo == null || !_wanted) return;
    if (ref.read(networkStatusProvider).value?.online == false) return;
    _busy = true;
    try {
      final joined = await repo.autoJoinNearby(rideId);
      if (joined != null && ref.mounted) {
        _log.info('riding with a nearby group (auto-join)');
        state = joined;
        ref.invalidate(myGroupsProvider);
      }
    } catch (e) {
      _log.fine('auto-join check failed, retrying next tick: $e');
    } finally {
      _busy = false;
    }
  }

  /// One-tap leave. The server won't auto-join this ride again.
  Future<void> leave() async {
    final joined = state;
    if (joined == null) return;
    await ref.read(myGroupsProvider.notifier).leave(joined.groupId);
    if (ref.mounted) state = null;
  }
}

final autoJoinProvider = NotifierProvider<AutoJoinController, AutoJoined?>(
  AutoJoinController.new,
);
