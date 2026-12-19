import '../../../core/utils/geo.dart';
import '../../tracking/domain/ride_metrics.dart';
import '../../tracking/domain/track_point.dart';
import 'log_entry.dart';

/// A stretch of time without riding or without a signal.
class QuietSpan {
  const QuietSpan(this.from, this.to, {required this.movedM});
  final TrackPoint from;
  final TrackPoint to;

  /// Straight line between the two ends.
  final double movedM;
  Duration get length => to.timeUtc.difference(from.timeUtc);
}

/// One calendar day of the ride.
class DayLeg {
  DayLeg(this.day, this.first) : last = first;

  /// Midnight at the start of the day, in the log's time zone.
  final DateTime day;
  final TrackPoint first;
  TrackPoint last;
  double distanceM = 0;
  Duration movingTime = Duration.zero;
}

/// Everything an evidence export says about a ride, worked out from its
/// stored points (ADR-022). Pure, so a test can check every number.
class RideEvidence {
  RideEvidence({
    required this.rideId,
    required this.title,
    required this.startedAt,
    required this.endedAt,
    required this.finished,
    required this.points,
    required this.log,
    this.pauses = const [],
    this.utcOffset = const Duration(hours: 5, minutes: 30),
  }) {
    _walk();
  }

  final String rideId;
  final String title;
  final DateTime startedAt;

  /// Finish, or the time of the export when [finished] is false.
  final DateTime endedAt;
  final bool finished;
  final List<TrackPoint> points;
  final List<LogEntry> log;
  final List<PauseSpan> pauses;

  /// Local time of the log book.
  final Duration utcOffset;

  /// Shorter stands are traffic lights.
  static const minStop = Duration(minutes: 5);
  static const _stopRadiusM = 30.0;

  /// No point for this long: the recording has a hole.
  static const minGap = Duration(minutes: 2);

  late final double distanceM;
  late final Duration movingTime;
  final days = <DayLeg>[];
  final stops = <QuietSpan>[];
  final gaps = <QuietSpan>[];

  /// Indexes in [points] where a new track segment starts.
  final segmentStarts = <int>[];

  /// From start to finish; nothing is deducted.
  Duration get elapsed => endedAt.difference(startedAt);

  DateTime local(DateTime t) => t.toUtc().add(utcOffset);

  void _walk() {
    final m = RideMetrics();
    var standFrom = 0;
    void closeStand(int last) {
      final a = points[standFrom], b = points[last];
      if (b.timeUtc.difference(a.timeUtc) >= minStop) {
        stops.add(QuietSpan(a, b, movedM: _d(a, b)));
      }
    }

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      var split = false;
      if (i == 0) {
        segmentStarts.add(0);
      } else {
        final prev = points[i - 1];
        split = pauses.any((x) => x.splits(prev.timeUtc, p.timeUtc));
        final hole = p.timeUtc.difference(prev.timeUtc) >= minGap;
        if (hole) gaps.add(QuietSpan(prev, p, movedM: _d(prev, p)));
        if (split || hole) segmentStarts.add(i);
        // A hole is listed as a hole, not as a stop: nobody knows.
        if (hole || _d(points[standFrom], p) > _stopRadiusM) {
          closeStand(i - 1);
          standFrom = i;
        }
      }
      final before = m.distanceM, moving = m.movingTime;
      m.add(p, newSegment: split);
      final l = local(p.timeUtc);
      final day = DateTime.utc(l.year, l.month, l.day);
      if (days.isEmpty || days.last.day != day) days.add(DayLeg(day, p));
      days.last
        ..last = p
        ..distanceM += m.distanceM - before
        ..movingTime += m.movingTime - moving;
    }
    if (points.isNotEmpty) closeStand(points.length - 1);
    distanceM = m.distanceM;
    movingTime = m.movingTime;
  }

  static double _d(TrackPoint a, TrackPoint b) =>
      haversineM(a.lat, a.lng, b.lat, b.lng);
}
