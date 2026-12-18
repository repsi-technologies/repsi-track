import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

final _log = Logger('screen_wake');

/// Stops the phone's screen from sleeping (true) or lets it sleep again.
typedef ScreenWake = Future<void> Function(bool on);

/// Best effort: a phone that refuses must never disturb a ride.
final screenWakeProvider = Provider<ScreenWake>(
  (ref) => (on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      _log.warning('keep screen on ($on) failed: $e');
    }
  },
);
