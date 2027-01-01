/// How fast the phone's battery goes down on this ride, from the moments the
/// percentage changed. The first reading may be about to change or just have
/// changed, so counting starts at the first change after it.
class BatteryDrain {
  static const window = Duration(hours: 2);
  static const minTime = Duration(minutes: 15);

  /// Percent the battery must have lost in [minTime] or more. Less than this
  /// says too little: the phone only reports whole percents.
  static const minDrop = 2;

  /// Phones switch off a little before they say 0%.
  static const offAtPercent = 2;

  final _changes = <(DateTime, int)>[];
  int? _last;

  void add(DateTime at, int percent, {required bool charging}) {
    final last = _last;
    _last = percent;
    // Charged on the way: what was measured before says nothing any more.
    if (charging || (last != null && percent > last)) {
      _changes.clear();
      return;
    }
    if (last == null || percent == last) return;
    _changes
      ..add((at, percent))
      ..removeWhere((c) => at.difference(c.$1) > window);
  }

  /// Percent per hour; null while there is too little to go by.
  double? perHour(DateTime now) {
    if (_changes.length < 2) return null;
    final (from, high) = _changes.first;
    final (to, low) = _changes.last;
    final drop = high - low;
    if (drop < minDrop || to.difference(from) < minTime) return null;
    double rate(int percent, Duration d) => percent / (d.inSeconds / 3600);
    final measured = rate(drop, to.difference(from));
    // The next percent is overdue: it drains slower than it did.
    final atMost = rate(drop + 1, now.difference(from));
    return atMost < measured ? atMost : measured;
  }

  /// When the phone switches off at this rate.
  DateTime? emptyAt(DateTime now) {
    final rate = perHour(now), percent = _last;
    if (rate == null || rate <= 0 || percent == null) return null;
    final left = (percent - offAtPercent).clamp(0, 100) / rate;
    return now.add(Duration(seconds: (left * 3600).round()));
  }
}
