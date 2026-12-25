import '../../../core/utils/geo.dart';
import 'location_sample.dart';
import 'track_point.dart';

/// Why a fix was not stored (docs/04 → Point filter).
enum RejectReason { lowAccuracy, outOfOrder, jump, standing, mocked }

/// Decides which raw fixes become stored points. Pure and deterministic.
class PointFilter {
  const PointFilter({
    this.maxAccuracyM = 25,
    this.maxSpeedMps = 25,
    this.minStepM = 5,
    this.allowMocked = false,
  });

  /// How often a record attempt stores a point while standing still, so a
  /// break in the log can't be mistaken for a lost signal (ADR-022).
  static const standingEvery = Duration(seconds: 60);

  /// Fixes less accurate than this only update the GPS-quality indicator.
  final double maxAccuracyM;

  /// Implied speed above this (90 km/h) from the last point is a GPS jump.
  final double maxSpeedMps;

  /// Closer than this to the last stored point: standing still. Fixes that
  /// are less accurate need a longer step ([movementStepM]).
  final double minStepM;

  /// Mock locations are accepted only in dev builds.
  final bool allowMocked;

  /// The step [s] must make from the last stored point to count as movement.
  double stepM(LocationSample s) => movementStepM(
    accuracyM: s.accuracyM,
    speedMps: s.speedMps,
    leastM: minStepM,
  );

  /// Returns null when [s] should be stored. [checkJump] is false for the
  /// first fix after a resume: the rider may have moved while paused, and the
  /// new stretch needs its first point even if they didn't. [keepStanding]
  /// lets a point through every [standingEvery] while the rider stands still.
  RejectReason? check(
    LocationSample s,
    TrackPoint? last, {
    bool checkJump = true,
    bool keepStanding = false,
  }) {
    if (s.isMocked && !allowMocked) return RejectReason.mocked;
    if (s.accuracyM > maxAccuracyM) return RejectReason.lowAccuracy;
    if (last == null) return null;
    if (!s.timestampUtc.isAfter(last.timeUtc)) return RejectReason.outOfOrder;
    if (checkJump) {
      final d = haversineM(last.lat, last.lng, s.lat, s.lng);
      final dt = s.timestampUtc.difference(last.timeUtc).inMilliseconds / 1000;
      if (d / dt > maxSpeedMps) return RejectReason.jump;
      if (d < stepM(s)) {
        return keepStanding && dt >= standingEvery.inSeconds
            ? null
            : RejectReason.standing;
      }
    }
    return null;
  }
}
