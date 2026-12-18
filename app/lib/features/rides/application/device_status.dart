import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Battery percentage, refreshed every minute while watched; null when the
/// platform can't report it.
final batteryLevelProvider = StreamProvider.autoDispose<int?>((ref) async* {
  final battery = Battery();
  Future<int?> read() async {
    try {
      return await battery.batteryLevel;
    } catch (_) {
      return null;
    }
  }

  yield await read();
  yield* Stream<void>.periodic(const Duration(minutes: 1))
      .asyncMap((_) => read());
});
