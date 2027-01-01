import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/ids.dart';
import '../../forecast/application/forecast_providers.dart';
import '../../rides/application/network_status.dart';
import '../../sync/application/sync_controller.dart';
import '../../tracking/application/tracking_providers.dart';
import '../data/share_store.dart';
import '../data/supabase_share_api.dart';
import '../domain/live_share.dart';

final _log = Logger('share');

/// Null without a backend.
final shareApiProvider = Provider<ShareApi?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : SupabaseShareApi(client);
});

final shareStoreProvider = Provider<ShareStore>(
  (ref) => ShareStore(ref.watch(appDatabaseProvider)),
);

/// What the next link shows. Remembered on this phone.
final shareOptionsProvider =
    NotifierProvider<ShareOptionsNotifier, ShareOptions>(
      ShareOptionsNotifier.new,
    );

class ShareOptionsNotifier extends Notifier<ShareOptions> {
  static const _key = 'share_options';

  @override
  ShareOptions build() {
    _load();
    return const ShareOptions();
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (saved == null || !ref.mounted) return;
      state = ShareOptions.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } catch (e) {
      _log.info('share options not loaded: $e');
    }
  }

  Future<void> set(ShareOptions o) async {
    state = o;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(o.toJson()));
    } catch (e) {
      _log.info('share options not saved: $e');
    }
  }
}

class SharingState {
  const SharingState({this.canShare = true, this.link, this.stopping = false});

  /// False in the web app (it doesn't record) and when signed out.
  final bool canShare;
  final LiveShare? link;

  /// A stopped link the server hasn't heard about yet, so it still opens.
  final bool stopping;

  bool get sharing => link != null;
}

/// The rider's live link (docs/06, ADR-019). [start] returns at once; telling
/// the server happens behind it and is repeated until it works.
final shareControllerProvider = NotifierProvider<ShareController, SharingState>(
  ShareController.new,
);

class ShareController extends Notifier<SharingState> {
  Timer? _retry;
  Timer? _expiry;
  int _failures = 0;
  Future<void>? _pushing;
  bool _again = false;
  String? _userId;

  DateTime _now() => ref.read(clockProvider)();
  ShareStore get _store => ref.read(shareStoreProvider);

  @override
  SharingState build() {
    ref.onDispose(() {
      _retry?.cancel();
      _expiry?.cancel();
    });
    _retry = _expiry = null;
    _userId = ref.watch(currentUserIdProvider);
    if (!ref.watch(recordingSupportedProvider) ||
        ref.watch(shareApiProvider) == null ||
        _userId == null) {
      ref.read(syncControllerProvider.notifier).setShared(false);
      return const SharingState(canShare: false);
    }
    ref.listen(
      rideRecorderProvider.select((r) => (r.rideId, r.phase)),
      (prev, next) => _onRide(prev?.$1, next.$1),
    );
    ref.listen(networkStatusProvider, (prev, next) {
      if (next.value?.online == true && prev?.value?.online != true) {
        _failures = 0;
        _push();
      }
    });
    _restore(_userId!);
    return const SharingState();
  }

  Future<void> _restore(String userId) async {
    try {
      final link = await _store.active(userId, _now());
      final stopping = (await _store.stopped(userId)).isNotEmpty;
      // A link made in the meantime wins.
      if (!ref.mounted || userId != _userId || state.link != null) return;
      state = SharingState(link: link, stopping: stopping);
      _onRide(null, ref.read(rideRecorderProvider).rideId);
      if (stopping || (link != null && !link.synced)) _push();
    } catch (e, st) {
      _log.warning('live link not restored', e, st);
    }
  }

  /// Makes a link for the ride in progress, or for the next one. Doesn't wait
  /// for the network.
  Future<LiveShare> start(ShareOptions options) async {
    final current = state.link;
    if (current != null) return current;
    final now = _now();
    final link = LiveShare(
      id: newId(),
      token: LiveShare.newToken(),
      options: options,
      createdAt: now,
      expiresAt: now.add(options.length.limit),
      rideId: ref.read(rideRecorderProvider).rideId,
    );
    await _change(link);
    return link;
  }

  /// Changes what people with the current link see.
  Future<void> show(ShareOptions options) async {
    final link = state.link;
    if (link == null) return;
    await _change(link.copyWith(options: options, synced: false));
  }

  Future<void> stop() async {
    final link = state.link;
    if (link == null) return;
    state = const SharingState(stopping: true);
    _tune();
    await _store.markStopped(link.id);
    _failures = 0;
    await _push();
  }

  Future<void> _change(LiveShare link) async {
    state = SharingState(link: link, stopping: state.stopping);
    _tune();
    await _store.save(_userId!, link);
    _failures = 0;
    unawaited(_push());
  }

  void _onRide(String? before, String? now) {
    final link = state.link;
    if (link != null) {
      if (now != null && link.rideId != now) {
        unawaited(_change(link.copyWith(rideId: now, synced: false)));
      } else if (now == null &&
          before == link.rideId &&
          before != null &&
          link.options.length == ShareLength.ride) {
        // Over with the ride. The server sees that from the finished ride.
        unawaited(_forget(link));
      }
    }
    _tune();
  }

  Future<void> _forget(LiveShare link) async {
    if (state.link?.id == link.id) {
      state = SharingState(stopping: state.stopping);
    }
    _tune();
    await _store.delete(link.id);
  }

  /// Keeps uploads quick while a link is open, and ends the link in time.
  void _tune() {
    final link = state.link;
    ref
        .read(syncControllerProvider.notifier)
        .setShared(
          link != null,
          phone: link?.options.showArrival ?? false ? _phone : null,
        );
    _expiry?.cancel();
    if (link != null) {
      final left = link.expiresAt.difference(_now());
      _expiry = Timer(left.isNegative ? Duration.zero : left, () {
        final now = state.link;
        if (now?.id == link.id) unawaited(_forget(link));
      });
    }
  }

  /// What the page shows besides the ride. Uploaded only while a link asks
  /// for it.
  Map<String, Object?> _phone() {
    final f = ref.read(rideForecastProvider).forecast;
    return {
      'battery': f?.batteryPercent,
      'charging': f?.charging ?? false,
      'eta': f?.arrivesAt?.toUtc().toIso8601String(),
    };
  }

  /// Tells the server what changed. One at a time; repeats until done.
  Future<void> _push() {
    _again = true;
    return _pushing ??= _run().whenComplete(() => _pushing = null);
  }

  Future<void> _run() async {
    while (_again) {
      _again = false;
      _retry?.cancel();
      final api = ref.read(shareApiProvider);
      final userId = _userId;
      if (api == null || userId == null) return;
      try {
        for (final id in await _store.stopped(userId)) {
          await api.stop(id);
          await _store.delete(id);
        }
        if (!ref.mounted) return;
        if (state.stopping) state = SharingState(link: state.link);
        final link = state.link;
        if (link != null && !link.synced) await _save(api, userId, link);
        _failures = 0;
      } catch (e) {
        if (!ref.mounted) return;
        _failures++;
        final wait = retryDelay(_failures);
        _log.info('live link not sent yet, again in ${wait.inSeconds} s: $e');
        _retry = Timer(wait, _push);
      }
      if (!ref.mounted) return;
    }
  }

  Future<void> _save(ShareApi api, String userId, LiveShare link) async {
    final seconds = link.expiresAt.difference(_now()).inSeconds;
    if (seconds <= 0) return _forget(link);
    final minutes = (seconds / 60).ceil();
    try {
      await api.save(link, minutes: minutes);
    } on RideNotUploaded {
      await ref.read(syncControllerProvider.notifier).syncNow(force: true);
      await api.save(link, minutes: minutes);
    }
    if (!ref.mounted) return;
    // Changed while the request was on its way: the next round sends that.
    if (!identical(state.link, link)) {
      if (state.link != null) _again = true;
      return;
    }
    final done = link.copyWith(synced: true);
    state = SharingState(link: done, stopping: state.stopping);
    await _store.save(userId, done);
  }

  /// Quick at first: someone is probably waiting for the link to open.
  @visibleForTesting
  static Duration retryDelay(int failures) =>
      Duration(seconds: const [2, 4, 8, 15, 30][(failures - 1).clamp(0, 4)]);
}
