import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/db/app_database.dart';
import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../../core/utils/geo.dart';
import '../../../core/utils/ids.dart';
import '../data/local_ride_store.dart';
import '../domain/location_access.dart';
import '../domain/location_provider.dart';
import '../domain/location_sample.dart';
import '../domain/point_filter.dart';
import '../domain/ride_metrics.dart';
import '../domain/ride_summary.dart';
import '../domain/track_point.dart';
import 'location_access_providers.dart';
import 'tracking_providers.dart';

final _log = Logger('recorder');

enum RecorderPhase { idle, recording, paused }

/// Everything the live ride screen needs. Rebuilt on every accepted fix.
class RecorderState {
  const RecorderState({
    required this.phase,
    this.rideId,
    this.startedAt,
    this.attempt,
    this.pauses = const [],
    this.distanceM = 0,
    this.movingTime = Duration.zero,
    this.maxSpeedMps = 0,
    this.avgSpeedMps = 0,
    this.elevationGainM = 0,
    this.elevationLossM = 0,
    this.caloriesKcal,
    this.speedMps = 0,
    this.track = const [],
    this.lastFix,
    this.lastFixAt,
    this.lastMoveAt,
    this.lastAccuracyM,
    this.gpsIssue,
    this.recoveredAt,
    this.stale = false,
  });

  static const idle = RecorderState(phase: RecorderPhase.idle);

  final RecorderPhase phase;
  final String? rideId;
  final DateTime? startedAt;

  /// Name of the record attempt this ride is; null for an ordinary ride.
  final String? attempt;
  bool get isAttempt => attempt != null;
  final List<PauseSpan> pauses;
  final double distanceM;
  final Duration movingTime;
  final double maxSpeedMps;
  final double avgSpeedMps;
  final double elevationGainM;
  final double elevationLossM;
  final int? caloriesKcal;

  /// Smoothed current speed for display (stored values stay raw).
  final double speedMps;

  /// Accepted fixes so far. [liveRouteProvider] turns them into the line.
  final List<TrackPoint> track;

  /// Latest fix, accepted or not — drives the map dot and GPS indicator.
  final GeoPoint? lastFix;

  /// When [lastFix] arrived (device clock); stale fixes mean no GPS signal.
  final DateTime? lastFixAt;

  /// When the rider last moved on (device clock).
  final DateTime? lastMoveAt;
  final double? lastAccuracyM;

  /// Set when the location stream failed; recording needs a retry.
  final String? gpsIssue;

  /// When it was rebuilt from storage, after the app was closed mid-ride.
  final DateTime? recoveredAt;

  /// Recovered ride whose last fix is over 6 h old: ask to finish it.
  final bool stale;

  bool get active => phase != RecorderPhase.idle;

  /// No fix for longer than this: the signal is gone.
  static const signalLostAfter = Duration(seconds: 15);
  static const _standsAfter = Duration(seconds: 10);

  bool hasSignal(DateTime now) =>
      lastFixAt != null && now.difference(lastFixAt!) < signalLostAfter;

  /// GPS works, but the rider isn't getting anywhere: a red light, a break.
  bool standsStill(DateTime now) =>
      phase == RecorderPhase.recording &&
      hasSignal(now) &&
      lastMoveAt != null &&
      now.difference(lastMoveAt!) >= _standsAfter;

  /// Moving time, running on for a moment between two fixes so the clock
  /// ticks evenly.
  Duration movingAt(DateTime now) {
    if (phase != RecorderPhase.recording ||
        standsStill(now) ||
        lastMoveAt == null ||
        speedMps < RideMetrics.movingSpeedMps) {
      return movingTime;
    }
    final since = now.difference(lastMoveAt!);
    if (since.isNegative) return movingTime;
    const most = Duration(seconds: 3);
    return movingTime + (since < most ? since : most);
  }

  /// The numbers so far, as a finished ride would store them.
  RideSummary summaryAt(DateTime now) => RideSummary(
    distanceM: distanceM,
    movingTime: movingTime,
    elapsedTime: elapsedAt(now),
    avgSpeedMps: avgSpeedMps,
    maxSpeedMps: maxSpeedMps,
    elevationGainM: elevationGainM,
    elevationLossM: elevationLossM,
    caloriesKcal: caloriesKcal,
    pointCount: track.length,
  );

  /// Time since the start without pauses. Nothing is ever deducted from a
  /// record attempt.
  Duration elapsedAt(DateTime now) => startedAt == null
      ? Duration.zero
      : activeTime(startedAt!, now, isAttempt ? const [] : pauses);

  RecorderState copyWith({
    RecorderPhase? phase,
    List<PauseSpan>? pauses,
    RideMetrics? metrics,
    int? Function()? caloriesKcal,
    double? speedMps,
    GeoPoint? lastFix,
    DateTime? lastFixAt,
    DateTime? lastMoveAt,
    double? lastAccuracyM,
    String? Function()? gpsIssue,
    DateTime? recoveredAt,
    bool? stale,
  }) => RecorderState(
    phase: phase ?? this.phase,
    rideId: rideId,
    startedAt: startedAt,
    attempt: attempt,
    pauses: pauses ?? this.pauses,
    distanceM: metrics?.distanceM ?? distanceM,
    movingTime: metrics?.movingTime ?? movingTime,
    maxSpeedMps: metrics?.maxSpeedMps ?? maxSpeedMps,
    avgSpeedMps: metrics?.avgSpeedMps ?? avgSpeedMps,
    elevationGainM: metrics?.elevationGainM ?? elevationGainM,
    elevationLossM: metrics?.elevationLossM ?? elevationLossM,
    caloriesKcal: caloriesKcal == null ? this.caloriesKcal : caloriesKcal(),
    speedMps: speedMps ?? this.speedMps,
    track: track,
    lastFix: lastFix ?? this.lastFix,
    lastFixAt: lastFixAt ?? this.lastFixAt,
    lastMoveAt: lastMoveAt ?? this.lastMoveAt,
    lastAccuracyM: lastAccuracyM ?? this.lastAccuracyM,
    gpsIssue: gpsIssue == null ? this.gpsIssue : gpsIssue(),
    recoveredAt: recoveredAt ?? this.recoveredAt,
    stale: stale ?? this.stale,
  );
}

/// The ride engine (docs/04): preflight → recording ⇄ paused → finished or
/// discarded. State is written to Drift on every transition and every point
/// is stored before it is shown, so a killed app can rebuild the ride.
class RideRecorder extends Notifier<RecorderState> {
  /// A recovered ride idle this long is offered for finishing, not resumed.
  static const staleAfter = Duration(hours: 6);

  /// A record attempt may be off for a long sleep or a broken phone.
  static const attemptStaleAfter = Duration(hours: 48);

  static const _speedSmoothing = 0.3;

  /// Faster than the speed a phone reports by mistake while lying still.
  static const _ridingMps = 1.5;

  StreamSubscription<LocationSample>? _sub;
  RideMetrics _metrics = RideMetrics();
  final _track = <TrackPoint>[];
  bool _newSegment = false;

  /// When the location stream was (re)started, on the phone's clock.
  DateTime? _listeningSince;

  /// A phone may first hand out the last position it knew, from another place.
  static const _cachedFixAge = Duration(seconds: 5);

  /// Only the first moments are checked, so a phone whose clock is wrong
  /// still records.
  static const _cachedFixWatch = Duration(seconds: 10);

  /// The location stream closed by itself.
  bool _ended = false;

  /// It reported an error, and nothing has come since.
  bool _failed = false;
  Future<void> _queue = Future.value();

  @override
  RecorderState build() {
    ref.onDispose(() => _sub?.cancel());
    return RecorderState.idle;
  }

  /// Completes when every fix received so far has been handled.
  @visibleForTesting
  Future<void> get drained => _queue;

  LocalRideStore get _store => ref.read(localRideStoreProvider);
  LocationProvider get _gps => ref.read(locationProviderProvider);
  PointFilter get _filter => ref.read(pointFilterProvider);
  DateTime _now() => ref.read(clockProvider)();

  /// Starts a new ride and the location stream. Call from the foreground
  /// (Start button): Android only allows starting the location service there.
  ///
  /// [attempt] names a record attempt: no pauses, and recording carries on by
  /// itself when the location comes back (ADR-022).
  Future<String> start({
    bool discovery = false,
    String? attempt,
    String? bikeId,
  }) async {
    if (state.active) throw StateError('A ride is already in progress');
    final readiness = await _gps.checkReadiness();
    if (readiness != ProviderReadiness.ready) {
      throw RideStartException(readiness);
    }
    await _askForPreciseLocation();
    await _askForRideNotification();
    final id = newId();
    final now = _now();
    await _store.createRide(
      id: id,
      startedAt: now,
      userId: ref.read(currentUserIdProvider),
      discovery: discovery,
      attempt: attempt,
      bikeId: bikeId,
    );
    _metrics = RideMetrics();
    _track.clear();
    state = RecorderState(
      phase: RecorderPhase.recording,
      rideId: id,
      startedAt: now,
      attempt: attempt,
      track: UnmodifiableListView(_track),
      caloriesKcal: _calories(),
    );
    _listen();
    _log.info('ride $id started');
    return id;
  }

  Future<void> pause() async {
    if (state.phase != RecorderPhase.recording || state.isAttempt) return;
    await _stopGps();
    final pauses = [...state.pauses, PauseSpan(_now())];
    await _store.setState(state.rideId!, RideStatus.paused, pauses, _now());
    state = state.copyWith(
      phase: RecorderPhase.paused,
      pauses: pauses,
      speedMps: 0,
    );
  }

  /// Resumes recording. Foreground only (see [start]).
  Future<void> resume() async {
    if (state.phase != RecorderPhase.paused) return;
    final issue = await _ensureLocation();
    if (issue != null) {
      state = state.copyWith(gpsIssue: () => issue);
      return;
    }
    final now = _now();
    final pauses = [...state.pauses];
    if (pauses.isNotEmpty && pauses.last.end == null) {
      pauses[pauses.length - 1] = pauses.last.close(now);
    }
    await _store.setState(state.rideId!, RideStatus.recording, pauses, now);
    state = state.copyWith(
      phase: RecorderPhase.recording,
      pauses: pauses,
      stale: false,
      gpsIssue: () => null,
    );
    _listen();
  }

  /// After a location failure auto-paused the ride: try again.
  Future<void> retryGps() async {
    if (state.phase == RecorderPhase.paused) return resume();
    if (state.phase != RecorderPhase.recording) return;
    final issue = await _ensureLocation();
    if (issue != null) {
      state = state.copyWith(gpsIssue: () => issue);
      return;
    }
    state = state.copyWith(gpsIssue: () => null);
    _listen();
  }

  /// The app is on screen again, where Android lets the location service
  /// start. Picks an attempt up again if the service had ended.
  ///
  /// On the website every ride starts listening again: Safari may leave the old
  /// request silent after the phone was locked. The stretch in between is
  /// joined with a straight line, like any other lost signal.
  Future<void> onForeground() async {
    if (ref.read(recordsOnlyOnScreenProvider)) {
      if (state.phase == RecorderPhase.recording) _listen(sameStretch: true);
      return;
    }
    bool broken() =>
        state.isAttempt &&
        state.phase == RecorderPhase.recording &&
        (_ended || _failed);
    if (!broken()) return;
    if (await _gps.checkReadiness() != ProviderReadiness.ready) return;
    if (broken()) _listen();
  }

  /// Before GPS restarts mid-ride: asks again for a location permission that
  /// was removed, or opens Settings when Android won't ask any more. Returns
  /// why recording can't continue, or null when it can.
  Future<String?> _ensureLocation() async {
    var readiness = await _gps.checkReadiness();
    final access = ref.read(locationAccessServiceProvider);
    if (readiness == ProviderReadiness.permissionDenied) {
      await access.request();
      readiness = await _gps.checkReadiness();
    }
    switch (readiness) {
      case ProviderReadiness.ready:
        return null;
      case ProviderReadiness.permissionDenied:
        return 'Location permission is needed to keep recording.';
      case ProviderReadiness.permissionDeniedForever:
        await access.openSettings();
        return 'Location is blocked for REPSI TRACK. Allow it in Settings, then tap Resume.';
      case ProviderReadiness.servicesDisabled:
        return 'Location is turned off. Turn it on, then tap Resume.';
      case ProviderReadiness.deviceUnavailable:
        return "Location isn't available on this device.";
    }
  }

  /// "Approximate" location (Android 12+, iOS 14+) is off by a kilometre or
  /// more and records nothing. Android shows its prompt for precise location
  /// again; recording never depends on the answer.
  Future<void> _askForPreciseLocation() async {
    final access = ref.read(locationAccessServiceProvider);
    if (await access.precise() == false) await access.request();
  }

  /// Android 13+: without the notification permission the ride notification
  /// is hidden, so ask once per start while Android still shows the prompt.
  /// Recording never depends on the answer.
  Future<void> _askForRideNotification() async {
    final notifications = ref.read(notificationAccessServiceProvider);
    if (await notifications.check() == LocationAccess.denied) {
      await notifications.request();
    }
  }

  /// Location failed mid-ride (permission revoked, GPS switched off): pause
  /// so the gap isn't counted, and say why (docs/08 field test 6).
  ///
  /// A record attempt isn't paused. Its location service stays alive, because
  /// Android doesn't let an app in the background start it again. With Google
  /// Play services its request outlives location being off; without them
  /// geolocator drops the request, and [onForeground] starts a new one.
  Future<void> _pauseForIssue(String issue) async {
    if (state.phase == RecorderPhase.recording) await pause();
    state = state.copyWith(gpsIssue: () => issue);
  }

  /// Stops recording, stores the summary and returns the ride id.
  /// [reachedSafely]: the rider wants people with the live link to know.
  Future<String> finish({bool reachedSafely = false}) async {
    if (!state.active) throw StateError('No ride in progress');
    await _stopGps();
    await _queue;
    final id = state.rideId!;
    final last = _metrics.last?.timeUtc;
    // A stale ride ends at its last fix, not hours later when it's closed.
    final end = state.stale && last != null ? last : _now();
    final pauses = [
      for (final p in state.pauses) p.end == null ? p.close(end) : p,
    ];
    final summary = RideSummary(
      distanceM: _metrics.distanceM,
      movingTime: _metrics.movingTime,
      elapsedTime: activeTime(
        state.startedAt!,
        end,
        state.isAttempt ? const [] : pauses,
      ),
      avgSpeedMps: _metrics.avgSpeedMps,
      maxSpeedMps: _metrics.maxSpeedMps,
      elevationGainM: _metrics.elevationGainM,
      elevationLossM: _metrics.elevationLossM,
      caloriesKcal: _calories(),
      pointCount: _metrics.pointCount,
    );
    await _store.finish(
      id,
      endedAt: end,
      pauses: pauses,
      summary: summary,
      reachedSafely: reachedSafely,
    );
    _reset();
    _log.info('ride $id finished: ${summary.toJson()}');
    return id;
  }

  Future<void> discard() async {
    if (!state.active) return;
    await _stopGps();
    await _queue;
    await _store.discard(state.rideId!, _now());
    _reset();
  }

  /// Rebuilds an unfinished ride after the app was closed or killed and, if
  /// it was recording, restarts the location stream. Call while the app is
  /// in the foreground. Returns true when a ride was recovered.
  Future<bool> restore() async {
    if (state.active) return false;
    final ride = await _store.unfinishedRide(ref.read(currentUserIdProvider));
    if (ride == null) return false;
    final pauses = LocalRideStore.decodePauses(ride.pausesJson);
    final points = await _store.points(ride.id);
    _metrics = RideMetrics();
    _track.clear();
    TrackPoint? prev;
    for (final p in points) {
      final split =
          prev != null && pauses.any((x) => x.splits(prev!.timeUtc, p.timeUtc));
      _metrics.add(p, newSegment: split);
      _track.add(p);
      prev = p;
    }
    final lastSeen = points.isEmpty ? ride.startedAt : points.last.timeUtc;
    final stale =
        _now().difference(lastSeen) >
        (ride.attempt == null ? staleAfter : attemptStaleAfter);
    var phase = ride.status == RideStatus.paused
        ? RecorderPhase.paused
        : RecorderPhase.recording;
    var spans = pauses;
    if (stale && phase == RecorderPhase.recording) {
      // Don't silently resume a ride abandoned hours ago.
      phase = RecorderPhase.paused;
      spans = [...pauses, PauseSpan(lastSeen)];
      await _store.setState(ride.id, RideStatus.paused, spans, _now());
    }
    state = RecorderState(
      phase: phase,
      rideId: ride.id,
      startedAt: ride.startedAt.toUtc(),
      attempt: ride.attempt,
      pauses: spans,
      track: UnmodifiableListView(_track),
      lastFix: points.isEmpty
          ? null
          : GeoPoint(points.last.lat, points.last.lng),
      recoveredAt: _now(),
      stale: stale,
    ).copyWith(metrics: _metrics, caloriesKcal: _calories);
    if (phase == RecorderPhase.recording) _listen();
    _log.info('ride ${ride.id} recovered (${points.length} points)');
    return true;
  }

  void _listen({bool sameStretch = false}) {
    _sub?.cancel();
    _ended = _failed = false;
    _listeningSince = _now();
    // An attempt has no pauses: a gap in it was ridden, or stood through.
    if (!sameStretch) {
      _newSegment = !state.isAttempt || _metrics.last == null;
    }
    _sub = _gps
        .start(TrackingProfile.moving)
        .listen(
          (s) => _queue = _queue
              .then((_) {
                _failed = false;
                return _onSample(s);
              })
              .catchError((Object e, StackTrace st) {
                _log.severe('point not saved', e, st);
                state = state.copyWith(
                  gpsIssue: () => "Couldn't save your position. Check that the phone has free storage.",
                );
              }),
          onError: (Object e) {
            _failed = true;
            _log.warning('location stream error: $e');
            _queue = _queue.then((_) => _pauseForIssue(_describe(e)));
          },
          onDone: () {
            _ended = true;
            if (state.phase == RecorderPhase.recording && _sub != null) {
              _queue = _queue.then(
                (_) => _pauseForIssue('Location updates stopped.'),
              );
            }
          },
        );
  }

  Future<void> _onSample(LocationSample s) async {
    if (state.phase != RecorderPhase.recording || _isCached(s)) return;
    final fix = GeoPoint(s.lat, s.lng);
    final reason = _filter.check(
      s,
      _metrics.last,
      checkJump: !_newSegment,
      keepStanding: state.isAttempt,
    );
    if (reason != null) {
      state = state.copyWith(
        speedMps: reason == RejectReason.standing
            ? _shownSpeed(s.speedMps ?? 0)
            : null,
        lastFix: _showable(reason, s) ? fix : null,
        lastFixAt: _now(),
        // Poor GPS needs a long step; the phone's own speed says it's riding.
        lastMoveAt:
            reason == RejectReason.standing && (s.speedMps ?? 0) >= _ridingMps
            ? _now()
            : null,
        lastAccuracyM: s.accuracyM,
      );
      return;
    }
    final standing =
        _metrics.last != null &&
        !_newSegment &&
        haversineM(_metrics.last!.lat, _metrics.last!.lng, s.lat, s.lng) <
            _filter.stepM(s);
    // Stored first; only then does it count (CLAUDE.md non-negotiable).
    await _store.insertPoint(state.rideId!, s);
    final p = TrackPoint.fromSample(s);
    final prev = _metrics.last;
    _metrics.add(p, newSegment: _newSegment);
    _track.add(p);
    // Display speed: the fix's own speed, else distance / time since the
    // previous point.
    var v = s.speedMps;
    if (v == null && prev != null && !_newSegment) {
      final dt = p.timeUtc.difference(prev.timeUtc).inMilliseconds / 1000;
      if (dt > 0) v = haversineM(prev.lat, prev.lng, p.lat, p.lng) / dt;
    }
    _newSegment = false;
    state = state.copyWith(
      metrics: _metrics,
      caloriesKcal: _calories,
      speedMps: v == null ? null : _shownSpeed(v),
      lastFix: fix,
      lastFixAt: _now(),
      lastMoveAt: standing ? null : _now(),
      lastAccuracyM: s.accuracyM,
      gpsIssue: () => null,
    );
  }

  bool _isCached(LocationSample s) {
    final since = _listeningSince;
    return s.source == LocationSource.phone &&
        since != null &&
        _now().difference(since) < _cachedFixWatch &&
        since.difference(s.timestampUtc) > _cachedFixAge;
  }

  /// Whether a fix that isn't stored may still say where the rider is, for the
  /// group's distances and the log. A jump or a cell-tower guess may not,
  /// unless there is nothing better yet.
  bool _showable(RejectReason reason, LocationSample s) => switch (reason) {
    RejectReason.standing => true,
    RejectReason.lowAccuracy => state.lastFix == null || s.accuracyM <= 100,
    _ => false,
  };

  double _shownSpeed(double v) =>
      state.speedMps + _speedSmoothing * (v - state.speedMps);

  int? _calories() => estimateCalories(
    weightKg: ref.read(riderWeightProvider),
    distanceM: _metrics.distanceM,
    movingTime: _metrics.movingTime,
  );

  Future<void> _stopGps() async {
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    await _gps.stop();
  }

  void _reset() {
    _metrics = RideMetrics();
    _track.clear();
    state = RecorderState.idle;
  }

  static String _describe(Object e) {
    final s = e.toString().toLowerCase();
    if (s.contains('service') && s.contains('disabled')) {
      return 'Location is turned off. Turn it on to keep recording.';
    }
    if (s.contains('permission')) {
      return 'Location permission was removed. Allow it to keep recording.';
    }
    return 'GPS stopped responding.';
  }
}

class RideStartException implements Exception {
  const RideStartException(this.readiness);
  final ProviderReadiness readiness;

  String get message => switch (readiness) {
    ProviderReadiness.servicesDisabled =>
      'Turn on location services to start a ride.',
    ProviderReadiness.permissionDenied =>
      'Allow location access to start a ride.',
    ProviderReadiness.permissionDeniedForever =>
      'Location is blocked for REPSI TRACK. Allow it in Settings to ride.',
    _ => 'Location isn\'t available on this device.',
  };

  @override
  String toString() => message;
}
