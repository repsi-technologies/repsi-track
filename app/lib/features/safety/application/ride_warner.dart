import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs/ride_prefs.dart';
import '../../voice/application/voice_providers.dart';
import '../data/ride_alerts.dart';
import 'ride_watch.dart';

/// Whether the rider can see the app now. Tests replace it.
final appOnScreenProvider = Provider<bool Function()>(
  (ref) =>
      () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
);

final rideWarnerProvider = Provider<RideWarner>(RideWarner.new);

/// Tells the rider something while they ride: out loud if they want that, and
/// as a notification when the app isn't on screen. The screen itself shows it
/// as well, which is the caller's part.
class RideWarner {
  RideWarner(this._ref);
  final Ref _ref;

  void warn(
    RideAlert alert, {
    required String title,
    required String body,
    required String aloud,
  }) {
    if (_ref.read(ridePrefsProvider).spokenWarnings) {
      unawaited(_ref.read(speakerProvider).say(aloud));
    }
    if (_ref.read(appOnScreenProvider)()) {
      unawaited(HapticFeedback.heavyImpact());
    } else {
      unawaited(_ref.read(rideAlertsProvider).show(alert, title, body));
    }
  }

  void clear(RideAlert alert) =>
      unawaited(_ref.read(rideAlertsProvider).cancel(alert));
}
