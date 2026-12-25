/// What the phone says out loud during a ride (ADR-031). Words are written
/// out, because voices read "km/h" in their own way.
abstract final class RideSpeech {
  static String progress({
    required double distanceM,
    required Duration time,
    required double avgSpeedMps,
    double? toGoM,
  }) => [
    kilometres((distanceM / 1000).floorToDouble() * 1000),
    duration(time),
    'Average ${_number(avgSpeedMps * 3.6)} kilometres an hour',
    if (toGoM != null && toGoM >= 1000) '${kilometres(toGoM)} to go',
  ].map((s) => '$s.').join(' ');

  static const offRoute = 'You are off the route.';
  static const backOnRoute = 'Back on the route.';
  static String arrived(String place) => 'You have arrived. $place.';

  static String kilometres(double m) {
    final km = (m / 1000).round();
    return km == 1 ? '1 kilometre' : '$km kilometres';
  }

  static String duration(Duration d) {
    final h = d.inHours, m = d.inMinutes.remainder(60);
    return [
      if (h > 0) h == 1 ? '1 hour' : '$h hours',
      if (m > 0 || h == 0) m == 1 ? '1 minute' : '$m minutes',
    ].join(' ');
  }

  /// 20.0 → "20", 20.7 → "20.7".
  static String _number(double v) {
    final s = v.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }
}
