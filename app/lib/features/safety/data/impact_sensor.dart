import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// How hard the phone is shaken, in m/s² including gravity (9.8 at rest).
abstract interface class ImpactSensor {
  Stream<double> start();
}

class PhoneImpactSensor implements ImpactSensor {
  const PhoneImpactSensor();

  @override
  Stream<double> start() =>
      // 50 times a second: a knock lasts a few hundredths.
      accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
          .map((e) => math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z));
}
