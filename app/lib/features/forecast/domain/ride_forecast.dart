import 'dart:math' as math;

/// What the rest of the ride looks like from here: arrival, sunset and the
/// phone's battery, all worked out on the phone (ADR-036).
class RideForecast {
  const RideForecast({
    this.remainingM,
    this.arrivesAt,
    this.arrivesAtM,
    this.sunsetAt,
    this.sunsetAtM,
    this.batteryEndsAt,
    this.batteryEndsAtM,
    this.batteryPercent,
    this.charging = false,
    this.destination,
  });

  /// Too soon to say how fast this ride goes.
  static const minRidden = 2000.0;
  static const minTime = Duration(minutes: 10);

  /// Nobody rides on through more than this without a night in between.
  static const _sameDay = Duration(hours: 18);

  /// Without a route there is nothing to compare with, so only a phone that is
  /// nearly empty is worth a warning.
  static const _soon = Duration(minutes: 90);
  static const _lowPercent = 30;

  factory RideForecast.from({
    required DateTime now,
    required double distanceM,
    required Duration elapsed,
    required double avgMovingMps,
    double? remainingM,
    String? destination,
    DateTime? sunsetAt,
    DateTime? batteryEndsAt,
    int? batteryPercent,
    bool charging = false,
  }) {
    final pace = paceMps(
      distanceM: distanceM,
      elapsed: elapsed,
      avgMovingMps: avgMovingMps,
    );
    double? riddenBy(DateTime? t) => t == null || pace == null
        ? null
        : distanceM + pace * math.max(0, t.difference(now).inSeconds);
    return RideForecast(
      remainingM: remainingM,
      destination: destination,
      arrivesAt: remainingM == null || pace == null
          ? null
          : now.add(Duration(seconds: (remainingM / pace).round())),
      arrivesAtM: remainingM == null ? null : distanceM + remainingM,
      sunsetAt: sunsetAt,
      sunsetAtM: riddenBy(sunsetAt),
      batteryEndsAt: charging ? null : batteryEndsAt,
      batteryEndsAtM: charging ? null : riddenBy(batteryEndsAt),
      batteryPercent: batteryPercent,
      charging: charging,
    );
  }

  /// Metres per second with breaks counted in, as the ride went so far. One
  /// long lunch doesn't make the rest of the day slow, so it is never less
  /// than 60% of the speed while moving.
  static double? paceMps({
    required double distanceM,
    required Duration elapsed,
    required double avgMovingMps,
  }) {
    if (distanceM < minRidden || elapsed < minTime || avgMovingMps <= 0) {
      return null;
    }
    return (distanceM / elapsed.inSeconds)
        .clamp(avgMovingMps * 0.6, avgMovingMps)
        .toDouble();
  }

  /// Metres still to ride; null without a route, or after arriving.
  final double? remainingM;
  final String? destination;
  final DateTime? arrivesAt;

  /// What the distance on the screen will say by then.
  final double? arrivesAtM;
  final DateTime? sunsetAt;
  final double? sunsetAtM;
  final DateTime? batteryEndsAt;
  final double? batteryEndsAtM;
  final int? batteryPercent;
  final bool charging;

  /// The phone switches off before the rider is there, or just about then.
  bool batteryShort(DateTime now) {
    final ends = batteryEndsAt;
    if (ends == null) return false;
    final there = arrivesAt;
    if (there == null || there.difference(now) > _sameDay) {
      return ends.difference(now) < _soon &&
          (batteryPercent ?? 100) <= _lowPercent;
    }
    return ends.isBefore(there.add(there.difference(now) * 0.1));
  }

  /// The sun sets before the rider is there.
  bool dark(DateTime now) =>
      sunsetAt != null &&
      arrivesAt != null &&
      arrivesAt!.difference(now) <= _sameDay &&
      sunsetAt!.isBefore(arrivesAt!);
}
