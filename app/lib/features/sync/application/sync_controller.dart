import 'dart:async';
import 'dart:io' show SocketException;
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/di/providers.dart';
import '../../rides/application/network_status.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../data/supabase_ride_sync_api.dart';
import '../data/sync_queue.dart';
import '../domain/sync_models.dart';
import 'sync_worker.dart';

final _log = Logger('sync');

enum SyncPhase {
  /// Nothing to do, or waiting for the next trigger.
  idle,
  syncing,

  /// No usable network; uploads resume when it comes back.
  offline,

  /// Last attempt failed; retrying at [SyncStatus.nextRetryAt].
  retrying,
  signedOut,

  /// No backend configured.
  unavailable,
}

class SyncStatus {
  const SyncStatus({
    this.phase = SyncPhase.idle,
    this.lastSyncAt,
    this.nextRetryAt,
    this.lastError,
    this.failures = 0,
  });

  final SyncPhase phase;

  /// Last time the server acknowledged an upload (this app session).
  final DateTime? lastSyncAt;
  final DateTime? nextRetryAt;
  final String? lastError;
  final int failures;

  SyncStatus copyWith({
    SyncPhase? phase,
    DateTime? lastSyncAt,
    DateTime? Function()? nextRetryAt,
    String? Function()? lastError,
    int? failures,
  }) => SyncStatus(
    phase: phase ?? this.phase,
    lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    nextRetryAt: nextRetryAt == null ? this.nextRetryAt : nextRetryAt(),
    lastError: lastError == null ? this.lastError : lastError(),
    failures: failures ?? this.failures,
  );
}

final syncQueueProvider = Provider<SyncQueue>(
  (ref) => SyncQueue(ref.watch(appDatabaseProvider)),
);

/// Null without a backend.
final rideSyncApiProvider = Provider<RideSyncApi?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : SupabaseRideSyncApi(client);
});

/// Group signals as they come back with an upload (ADR-040). They travel this
/// way because uploads go on with the screen off, when the group channel is
/// closed.
final incomingSignalsProvider =
    Provider<StreamController<List<Map<String, dynamic>>>>((ref) {
      final c = StreamController<List<Map<String, dynamic>>>.broadcast();
      ref.onDispose(c.close);
      return c;
    });

/// Random source for retry jitter; fixed in tests.
final syncRandomProvider = Provider<Random>((ref) => Random());

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);

/// Decides when to upload (docs/04 → Sync worker): when the network comes
/// back, every 30 s, on app resume, at sign-in and when a ride ends. Every 4 s
/// while someone follows the ride: through a live link ([setShared]) or in a
/// group (the server says so, ADR-021). Failures back off 2^n s (max 5 min)
/// plus jitter.
class SyncController extends Notifier<SyncStatus> {
  static const period = Duration(seconds: 30);

  /// How often points go up while someone may be watching.
  static const livePeriod = Duration(seconds: 4);
  static const maxBackoff = Duration(minutes: 5);

  /// While others follow the ride, longest silence towards the server.
  static const liveTouch = Duration(seconds: 20);

  Timer? _tick;
  Timer? _live;
  Timer? _retry;
  bool _shared = false;
  Map<String, Object?> Function()? _phone;

  /// [SyncAck.followed] for the ride being recorded.
  bool? _followed;
  AppLifecycleListener? _lifecycle;
  Future<void>? _running;

  DateTime _now() => ref.read(clockProvider)();

  @override
  SyncStatus build() {
    if (!ref.watch(recordingSupportedProvider) ||
        ref.watch(rideSyncApiProvider) == null) {
      return const SyncStatus(phase: SyncPhase.unavailable);
    }
    ref.onDispose(() {
      _tick?.cancel();
      _live?.cancel();
      _retry?.cancel();
      _lifecycle?.dispose();
    });
    _live = null;
    _followed = null;
    ref.listen(networkStatusProvider, (prev, next) {
      final was = prev?.value?.online;
      final now = next.value?.online;
      if (now == true && was != true) {
        syncNow(force: true);
      } else if (now == false && state.phase != SyncPhase.syncing) {
        state = state.copyWith(phase: SyncPhase.offline);
      }
    });
    ref.listen(currentUserIdProvider, (prev, next) {
      if (next == prev) return;
      _followed = null;
      _tuneLive();
      if (next != null) syncNow(force: true);
    });
    ref.listen(rideRecorderProvider.select((s) => s.phase), (prev, next) {
      final over = next == RecorderPhase.idle;
      // Upload the end of a ride right away, and a pause that others can see.
      if (prev != null && (over || _shared || _followed != null)) {
        syncNow(force: true);
      }
      if (over) _followed = null;
      _tuneLive();
    });
    // Group members see a silent rider as offline, so stay in touch with them.
    _tick = Timer.periodic(period, (_) => syncNow(live: _followed != null));
    _lifecycle = AppLifecycleListener(onResume: () => syncNow(force: true));
    // No upload at build: the first network reading (above) starts one, so
    // an offline launch doesn't begin with a failed request and a backoff.
    return const SyncStatus();
  }

  /// A live link to this rider is open (docs/06, ADR-019). [phone] gives the
  /// battery and arrival time, if the link shows them.
  void setShared(bool shared, {Map<String, Object?> Function()? phone}) {
    _phone = phone;
    if (_shared == shared) return;
    _shared = shared;
    _tuneLive();
  }

  /// One timer for links and groups, so together they don't upload twice.
  void _tuneLive() {
    final riding =
        ref.read(rideRecorderProvider).phase == RecorderPhase.recording;
    if (riding &&
        (_shared || _followed == true) &&
        state.phase != SyncPhase.unavailable) {
      _live ??= Timer.periodic(livePeriod, (_) => syncNow(live: true));
    } else {
      _live?.cancel();
      _live = null;
    }
  }

  @visibleForTesting
  bool get uploadsLive => _live != null;

  /// Runs one upload pass unless one is running (then joins it). Without
  /// [force], a pending backoff is respected. [live]: people are following
  /// the ride, so stay in touch even when there is nothing new.
  Future<void> syncNow({bool force = false, bool live = false}) =>
      _running ??= _run(force, live).whenComplete(() => _running = null);

  Future<void> _run(bool force, bool live) async {
    if (!ref.mounted || state.phase == SyncPhase.unavailable) return;
    final api = ref.read(rideSyncApiProvider);
    final userId = ref.read(currentUserIdProvider);
    if (api == null) return;
    if (userId == null) {
      state = state.copyWith(phase: SyncPhase.signedOut);
      return;
    }
    // Unknown network (still probing) counts as worth a try.
    if (ref.read(networkStatusProvider).value?.online == false) {
      state = state.copyWith(phase: SyncPhase.offline);
      return;
    }
    final now = _now();
    final retryAt = state.nextRetryAt;
    if (!force && retryAt != null && now.isBefore(retryAt)) return;

    _retry?.cancel();
    state = state.copyWith(phase: SyncPhase.syncing);
    final worker = SyncWorker(
      queue: ref.read(syncQueueProvider),
      api: api,
      now: _now,
      liveSummary: (id) {
        final ride = ref.read(rideRecorderProvider);
        return ride.rideId == id ? ride.summaryAt(_now()).toJson() : null;
      },
      livePhone: (id) =>
          ref.read(rideRecorderProvider).rideId == id ? _phone?.call() : null,
    );
    try {
      var run = await worker.run(userId, live: live);
      if (!ref.mounted) return;
      final rideId = ref.read(rideRecorderProvider).rideId;
      final quiet = state.lastSyncAt == null
          ? liveTouch
          : _now().difference(state.lastSyncAt!);
      if (live && run.requests == 0 && rideId != null && quiet >= liveTouch) {
        run = await worker.touch(rideId);
        if (!ref.mounted) return;
      }
      if (run.requests > 0) {
        _log.fine('uploaded ${run.points} points in ${run.requests} calls');
      }
      state = SyncStatus(
        lastSyncAt: run.requests > 0 ? _now() : state.lastSyncAt,
      );
      if (run.signals.isNotEmpty) {
        ref.read(incomingSignalsProvider).add(run.signals);
      }
      if (rideId != null && run.followed.containsKey(rideId)) {
        _followed = run.followed[rideId];
        _tuneLive();
      }
    } catch (e, st) {
      if (!ref.mounted) return;
      final failures = state.failures + 1;
      final delay = backoff(failures, ref.read(syncRandomProvider));
      _log.warning('upload failed (attempt $failures): $e', e, st);
      state = state.copyWith(
        phase: SyncPhase.retrying,
        failures: failures,
        nextRetryAt: () => _now().add(delay),
        lastError: () => describe(e),
      );
      _retry = Timer(delay, syncNow);
    }
  }

  /// 2^n seconds, capped at 5 minutes, plus up to 20 % jitter so phones
  /// that reconnect together don't retry together.
  @visibleForTesting
  static Duration backoff(int failures, Random random) {
    final base = min(pow(2, failures).toInt(), maxBackoff.inSeconds);
    final jitterMs = (base * 1000 * 0.2 * random.nextDouble()).round();
    return Duration(seconds: base, milliseconds: jitterMs);
  }

  @visibleForTesting
  static String describe(Object e) => switch (e) {
    SocketException() => 'No connection to the server.',
    TimeoutException() => 'The server took too long to answer.',
    PostgrestException(message: final m) when m.contains('rate_limited') =>
      'Uploading too fast; slowing down.',
    PostgrestException(message: final m) => 'Server error: $m',
    AuthException() => 'Sign-in expired. Open the app online to refresh it.',
    SyncProtocolException() => e.toString(),
    _ => 'Upload failed.',
  };
}
