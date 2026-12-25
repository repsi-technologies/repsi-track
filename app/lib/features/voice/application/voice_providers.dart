import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/prefs/ride_prefs.dart';
import '../../routes/application/route_follow.dart';
import '../../routes/domain/route_follower.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../data/tts_speaker.dart';
import '../domain/ride_speech.dart';

final speakerProvider = Provider<Speaker>((ref) => TtsSpeaker());

/// Speaks every few kilometres and when the rider leaves the route, on any
/// screen and with the screen off. Silent unless the rider turned it on.
final voiceUpdatesProvider = Provider<void>((ref) {
  // Kilometre marks already passed, for the ride they belong to.
  String? ride;
  var passed = 0;
  int? step;

  void say(String text) => unawaited(ref.read(speakerProvider).say(text));

  void check(RecorderState r) {
    final every = ref.read(ridePrefsProvider).voiceEveryKm;
    if (every == null || !r.active) {
      ride = null;
      return;
    }
    final mark = r.distanceM ~/ (every * 1000);
    // A ride picked up again after the app closed, or a changed setting:
    // what lies behind isn't read out.
    if (ride != r.rideId || step != every) {
      ride = r.rideId;
      step = every;
      passed = mark;
      return;
    }
    if (mark <= passed) return;
    passed = mark;
    final now = ref.read(clockProvider)();
    final follow = ref.read(routeFollowProvider);
    say(
      RideSpeech.progress(
        distanceM: r.distanceM,
        time: !r.isAttempt && ref.read(ridePrefsProvider).autoPause
            ? r.movingAt(now)
            : r.elapsedAt(now),
        avgSpeedMps: r.avgSpeedMps,
        toGoM: follow?.status == FollowStatus.onRoute
            ? follow!.remainingM
            : null,
      ),
    );
  }

  ref.listen(rideRecorderProvider, (_, r) => check(r), fireImmediately: true);
  ref.listen(ridePrefsProvider.select((p) => p.voiceEveryKm), (_, _) {
    check(ref.read(rideRecorderProvider));
  });
  ref.listen(routeFollowProvider, (before, now) {
    if (ref.read(ridePrefsProvider).voiceEveryKm == null) return;
    if (before == null || now == null || before.status == now.status) return;
    switch (now.status) {
      case FollowStatus.offRoute:
        say(RideSpeech.offRoute);
      case FollowStatus.onRoute when before.status == FollowStatus.offRoute:
        say(RideSpeech.backOnRoute);
      case FollowStatus.arrived:
        say(RideSpeech.arrived(now.route.destination));
      case _:
    }
  });
});
