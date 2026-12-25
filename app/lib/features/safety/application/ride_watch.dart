import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/di/providers.dart';
import '../../../core/prefs/ride_prefs.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../voice/application/voice_providers.dart';
import '../data/impact_sensor.dart';
import '../data/ride_alerts.dart';
import '../domain/crash_detector.dart';

final _log = Logger('ride_watch');

final rideAlertsProvider = Provider<RideAlerts>((ref) => LocalRideAlerts());
final impactSensorProvider = Provider<ImpactSensor>(
  (ref) => const PhoneImpactSensor(),
);

/// Browsers and computers can't do the crash check.
final crashCheckSupportedProvider = Provider<bool>(
  (ref) =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS),
);

class RideWatchState {
  const RideWatchState({this.stoppedSince, this.crashAt, this.answerBy});

  /// Set while the app asks "all OK?" after a long stop.
  final DateTime? stoppedSince;

  /// Set from a likely crash until the rider says they're OK.
  final DateTime? crashAt;
  final DateTime? answerBy;

  bool get crash => crashAt != null;

  /// Nobody answered in time: now the phone speaks to people nearby.
  bool unanswered(DateTime now) => crash && !now.isBefore(answerBy!);
}

/// Looks after the rider while a ride records, on any screen and with the
/// screen off: asks after a long stop and after a likely crash. It tells
/// nobody by itself; a phone app may not (ADR-032).
final rideWatchProvider = NotifierProvider<RideWatch, RideWatchState>(
  RideWatch.new,
);

class RideWatch extends Notifier<RideWatchState> {
  static const tick = Duration(seconds: 5);
  static const answerTime = Duration(seconds: 30);

  static const _askText = 'Are you OK? Open REPSI and tap I am OK.';
  static const _helpText =
      'Help needed. This cyclist may have had a crash. Please call 1 1 2.';
  static const _askEvery = Duration(seconds: 10);
  static const _helpEvery = Duration(seconds: 15);
  static const _helpFor = Duration(minutes: 5);

  Timer? _timer;
  StreamSubscription<double>? _impacts;
  final _detector = CrashDetector();
  DateTime? _askedAbout;
  DateTime? _spokeAt;

  DateTime _now() => ref.read(clockProvider)();
  RecorderState get _ride => ref.read(rideRecorderProvider);

  @override
  RideWatchState build() {
    ref.onDispose(_stop);
    ref.listen(
      rideRecorderProvider.select((r) => (r.rideId, r.phase)),
      (before, now) => _onRide(before?.$1, now.$1),
      fireImmediately: true,
    );
    ref.listen(ridePrefsProvider.select((p) => p.crashCheck), (_, _) {
      _watchImpacts();
    });
    ref.listen(rideRecorderProvider.select((r) => (r.speedMps, r.lastFixAt)), (
      _,
      s,
    ) {
      if (s.$2 != null) _detector.speed(s.$1, s.$2!);
    });
    return const RideWatchState();
  }

  void _onRide(String? before, String? ride) {
    if (ride == null) {
      _stop();
      if (before != null) _clear();
      return;
    }
    if (before != ride) unawaited(ref.read(rideAlertsProvider).prepare());
    _timer ??= Timer.periodic(tick, (_) => _look());
    _watchImpacts();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _impacts?.cancel();
    _impacts = null;
    _detector.reset();
    _askedAbout = null;
  }

  void _watchImpacts() {
    final wanted =
        ref.read(crashCheckSupportedProvider) &&
        ref.read(ridePrefsProvider).crashCheck &&
        _ride.phase == RecorderPhase.recording;
    if (wanted == (_impacts != null)) return;
    if (!wanted) {
      _impacts?.cancel();
      _impacts = null;
      _detector.reset();
      return;
    }
    _impacts = ref
        .read(impactSensorProvider)
        .start()
        .listen(
          (g) => _detector.acceleration(g, _now()),
          onError: (Object e) => _log.info('no crash check: $e'),
        );
  }

  void _look() {
    final now = _now();
    final ride = _ride;
    if (state.crash) return _crashTick(now);
    if (_impacts != null && _detector.check(now, lastMoveAt: ride.lastMoveAt)) {
      return _crashed(now);
    }
    _checkStop(ride, now);
  }

  void _checkStop(RecorderState ride, DateTime now) {
    final moved = ride.lastMoveAt;
    if (state.stoppedSince != null && moved != state.stoppedSince) {
      _clearStop();
    }
    final minutes = ref.read(ridePrefsProvider).longStopMin;
    // An attempt lasts for days, with nights in it.
    if (minutes == null ||
        moved == null ||
        moved == _askedAbout ||
        ride.isAttempt ||
        ride.phase != RecorderPhase.recording ||
        !ride.hasSignal(now) ||
        now.difference(moved) < Duration(minutes: minutes)) {
      return;
    }
    _askedAbout = moved;
    state = RideWatchState(stoppedSince: moved);
    unawaited(
      ref
          .read(rideAlertsProvider)
          .show(
            RideAlert.longStop,
            'All OK?',
            'You stopped $minutes minutes ago and your ride is still recording.',
          ),
    );
  }

  void _crashed(DateTime now) {
    _log.warning('likely crash');
    _clearStop();
    state = RideWatchState(crashAt: now, answerBy: now.add(answerTime));
    unawaited(
      ref
          .read(rideAlertsProvider)
          .show(RideAlert.crash, 'Are you OK?', 'That looked like a crash.'),
    );
    _speak(_askText, now);
  }

  void _crashTick(DateTime now) {
    if (state.unanswered(now)) {
      if (now.difference(state.answerBy!) > _helpFor) return;
      if (now.difference(_spokeAt!) >= _helpEvery ||
          _spokeAt!.isBefore(state.answerBy!)) {
        _speak(_helpText, now);
      }
      return;
    }
    // Riding again without having heard the question.
    final moved = _ride.lastMoveAt;
    if (moved != null &&
        moved.isAfter(state.crashAt!.add(const Duration(seconds: 5)))) {
      return imOk();
    }
    if (now.difference(_spokeAt!) >= _askEvery) _speak(_askText, now);
  }

  void _speak(String text, DateTime now) {
    _spokeAt = now;
    unawaited(ref.read(speakerProvider).say(text, urgent: true));
  }

  /// The rider answered, to either question.
  void imOk() {
    if (state.crash) unawaited(ref.read(speakerProvider).stop());
    _clear();
  }

  void _clear() {
    final s = state;
    if (s.crash) {
      unawaited(ref.read(rideAlertsProvider).cancel(RideAlert.crash));
    }
    _clearStop();
    _detector.reset();
    state = const RideWatchState();
  }

  void _clearStop() {
    if (state.stoppedSince == null) return;
    unawaited(ref.read(rideAlertsProvider).cancel(RideAlert.longStop));
    state = const RideWatchState();
  }
}
