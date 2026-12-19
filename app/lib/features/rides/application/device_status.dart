import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Battery percentage and whether it is charging, refreshed every minute
/// while watched; null when the platform can't report it.
typedef BatteryStatus = ({int percent, bool charging});

final batteryProvider = StreamProvider.autoDispose<BatteryStatus?>((
  ref,
) async* {
  final battery = Battery();
  Future<BatteryStatus?> read() async {
    try {
      final state = await battery.batteryState;
      return (
        percent: await battery.batteryLevel,
        charging:
            state == BatteryState.charging ||
            state == BatteryState.full ||
            state == BatteryState.connectedNotCharging,
      );
    } catch (_) {
      return null;
    }
  }

  yield await read();
  yield* Stream<void>.periodic(const Duration(minutes: 1))
      .asyncMap((_) => read());
});
