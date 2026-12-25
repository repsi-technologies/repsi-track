import 'dart:math' as math;

import 'location_sample.dart';

/// An accepted fix as the metrics engine sees it (UTC time).
class TrackPoint {
  const TrackPoint({
    required this.lat,
    required this.lng,
    required this.timeUtc,
    required this.accuracyM,
    this.altitudeM,
    this.speedMps,
  });

  factory TrackPoint.fromSample(LocationSample s) => TrackPoint(
    lat: s.lat,
    lng: s.lng,
    timeUtc: s.timestampUtc,
    accuracyM: s.accuracyM,
    altitudeM: s.altitudeM,
    speedMps: s.speedMps,
  );

  final double lat;
  final double lng;
  final DateTime timeUtc;
  final double accuracyM;
  final double? altitudeM;
  final double? speedMps;
}

/// How far a fix must be from the last stored point to count as movement.
/// While the rider stands still the position wanders by about its accuracy, so
/// the worse the fix and the less sure the phone is of moving, the further.
/// Nothing is lost: distance is measured from the stored point.
double movementStepM({
  required double accuracyM,
  double? speedMps,
  double leastM = 5,
}) {
  final share = speedMps == null
      ? 1.0
      : speedMps < 0.7
      ? 2.5
      : 1.0;
  return math.max(leastM, accuracyM * share);
}

/// A pause in a ride. [end] is null while the ride is still paused.
class PauseSpan {
  const PauseSpan(this.start, [this.end]);

  final DateTime start;
  final DateTime? end;

  PauseSpan close(DateTime at) => PauseSpan(start, at);

  /// True when this pause began after [a] and at or before [b] — i.e. the
  /// segment a→b spans a pause and must not count as riding.
  bool splits(DateTime a, DateTime b) => start.isAfter(a) && !start.isAfter(b);

  List<int?> toJson() => [
    start.millisecondsSinceEpoch,
    end?.millisecondsSinceEpoch,
  ];

  static PauseSpan fromJson(List<dynamic> j) => PauseSpan(
    DateTime.fromMillisecondsSinceEpoch(j[0] as int, isUtc: true),
    j[1] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(j[1] as int, isUtc: true),
  );
}

/// Ride time minus pauses, between [start] and [end].
Duration activeTime(DateTime start, DateTime end, List<PauseSpan> pauses) {
  var total = end.difference(start);
  for (final p in pauses) {
    final s = p.start.isBefore(start) ? start : p.start;
    final e = p.end == null || p.end!.isAfter(end) ? end : p.end!;
    if (e.isAfter(s)) total -= e.difference(s);
  }
  return total.isNegative ? Duration.zero : total;
}
