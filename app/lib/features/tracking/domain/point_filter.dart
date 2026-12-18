import '../../../core/utils/geo.dart';
import 'location_sample.dart';
import 'track_point.dart';

/// Why a fix was not stored (docs/04 → Point filter).
enum RejectReason { lowAccuracy, outOfOrder, jump, mocked }

/// Decides which raw fixes become stored points. Pure and deterministic.
class PointFilter {
  const PointFilter({
    this.maxAccuracyM = 25,
    this.maxSpeedMps = 25,
    this.allowMocked = false,
  });

  /// Fixes less accurate than this only update the GPS-quality indicator.
  final double maxAccuracyM;

  /// Implied speed above this (90 km/h) from the last point is a GPS jump.
  final double maxSpeedMps;

  /// Mock locations are accepted only in dev builds.
  final bool allowMocked;

  /// Returns null when [s] should be stored. [checkJump] is false for the
  /// first fix after a resume, when the rider may have moved while paused.
  RejectReason? check(
    LocationSample s,
    TrackPoint? last, {
    bool checkJump = true,
  }) {
    if (s.isMocked && !allowMocked) return RejectReason.mocked;
    if (s.accuracyM > maxAccuracyM) return RejectReason.lowAccuracy;
    if (last == null) return null;
    if (!s.timestampUtc.isAfter(last.timeUtc)) return RejectReason.outOfOrder;
    if (checkJump) {
      final d = haversineM(last.lat, last.lng, s.lat, s.lng);
      final dt = s.timestampUtc.difference(last.timeUtc).inMilliseconds / 1000;
      if (d / dt > maxSpeedMps) return RejectReason.jump;
    }
    return null;
  }
}
