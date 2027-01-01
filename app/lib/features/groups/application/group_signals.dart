import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/ids.dart';
import '../../safety/application/ride_warner.dart';
import '../../safety/data/ride_alerts.dart';
import '../../sync/application/sync_controller.dart';
import '../../tracking/application/tracking_providers.dart';
import '../domain/group_signal.dart';

/// Sends one signal; [id] makes a repeat harmless. Throws when it couldn't go.
/// Null without a backend. Tests replace it.
typedef SendSignal = Future<void> Function(
  String groupId,
  SignalKind kind,
  String id,
);

final sendSignalProvider = Provider<SendSignal?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return (groupId, kind, id) => client
      .rpc<void>(
        'send_group_signal',
        params: {'p_group_id': groupId, 'p_signal': kind.wire, 'p_id': id},
      )
      .timeout(const Duration(seconds: 15));
});

/// The last signal from the group, until the rider has seen it.
final groupSignalsProvider = NotifierProvider<GroupSignals, GroupSignal?>(
  GroupSignals.new,
);

/// Hears signals during a ride, with the screen off too: they come back with
/// the ride's own uploads (ADR-040).
class GroupSignals extends Notifier<GroupSignal?> {
  static const showFor = Duration(minutes: 2);

  final _heard = <String>{};
  Timer? _hide;

  @override
  GroupSignal? build() {
    _heard.clear();
    ref.watch(currentUserIdProvider);
    final riding = ref.watch(
      rideRecorderProvider.select((r) => r.rideId != null),
    );
    ref.onDispose(() => _hide?.cancel());
    if (!riding) return null;
    final sub = ref.watch(incomingSignalsProvider).stream.listen(_hear);
    ref.onDispose(sub.cancel);
    return null;
  }

  void _hear(List<Map<String, dynamic>> raw) {
    final now = ref.read(clockProvider)();
    final fresh = [
      for (final m in raw)
        if (GroupSignal.parse(m, now) case final s? when _heard.add(s.id)) s,
    ]..sort((a, b) => a.at.compareTo(b.at));
    if (fresh.isEmpty) return;
    final last = fresh.last;
    ref
        .read(rideWarnerProvider)
        .warn(
          RideAlert.signal,
          title: last.text,
          body: 'From your group',
          aloud: [for (final s in fresh) s.aloud(now)].join(' '),
        );
    _hide?.cancel();
    _hide = Timer(showFor, seen);
    state = last;
  }

  void seen() {
    _hide?.cancel();
    if (ref.mounted) state = null;
  }

  /// Null when it went out, else why it didn't. Never sent later by itself:
  /// "wait for me" is no use in an hour.
  Future<String?> send(String groupId, SignalKind kind) async {
    final send = ref.read(sendSignalProvider);
    if (send == null) return 'Sign in to send signals.';
    final id = newId();
    try {
      await send(groupId, kind, id);
      return null;
    } on PostgrestException catch (e) {
      return e.message.contains('rate_limited')
          ? 'That was a lot of signals. Wait a minute.'
          : 'Not sent. Your group didn\'t hear it.';
    } catch (_) {
      return 'No connection. Your group didn\'t hear it.';
    }
  }
}
