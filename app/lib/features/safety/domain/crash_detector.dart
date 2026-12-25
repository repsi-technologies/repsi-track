/// Tells a likely crash from a pothole (ADR-032): a hard knock while riding,
/// after which the rider doesn't move on. Times are the phone's clock.
///
/// The limits come from what phones can measure, not from recorded crashes.
/// They need rides on real roads before anyone relies on them (docs/08).
class CrashDetector {
  /// About 6 g. Many phones measure up to 8 g.
  static const impactMps2 = 60.0;

  /// 14 km/h.
  static const ridingMps = 4.0;

  /// GPS speed lags behind the knock.
  static const speedAge = Duration(seconds: 8);

  /// A bike slides or rolls on for a moment; later movement is riding.
  static const settles = Duration(seconds: 8);

  static const stillFor = Duration(seconds: 30);

  DateTime? _fastAt;
  DateTime? _impactAt;

  void speed(double mps, DateTime at) {
    if (mps >= ridingMps) _fastAt = at;
  }

  void acceleration(double mps2, DateTime at) {
    if (mps2 < impactMps2 || _impactAt != null) return;
    final fast = _fastAt;
    if (fast != null && at.difference(fast) <= speedAge) _impactAt = at;
  }

  /// True once, when the rider has lain still since a knock. Call every few
  /// seconds.
  bool check(DateTime now, {DateTime? lastMoveAt}) {
    final hit = _impactAt;
    if (hit == null) return false;
    if (lastMoveAt != null && lastMoveAt.isAfter(hit.add(settles))) {
      _impactAt = null;
      return false;
    }
    if (now.difference(hit) < stillFor) return false;
    reset();
    return true;
  }

  void reset() => _fastAt = _impactAt = null;
}
