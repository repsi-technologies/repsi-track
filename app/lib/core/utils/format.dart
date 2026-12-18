/// Display formatting for ride metrics. Metric units (India-first).
abstract final class Fmt {
  static String km(double metres, {int decimals = 1}) =>
      (metres / 1000).toStringAsFixed(decimals);

  static String kmh(double mps) => (mps * 3.6).toStringAsFixed(1);

  static String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  static String durationShort(Duration d) {
    if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    return '${d.inMinutes}m';
  }

  /// Minutes and seconds per kilometre: "3:05".
  static String pace(Duration d) => d == Duration.zero
      ? '0:00'
      : '${d.inMinutes}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  /// "now", "45 s ago", "3 min ago", "2 h ago".
  static String ago(Duration d) {
    if (d.inSeconds < 10) return 'now';
    if (d.inSeconds < 60) return '${d.inSeconds} s ago';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String date(DateTime t) {
    final l = t.toLocal();
    return '${_days[l.weekday - 1]}, ${l.day} ${_months[l.month - 1]}';
  }

  static String time(DateTime t) {
    final l = t.toLocal();
    final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
    return '$h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
  }

  static String metres(double m) => m < 1000 ? '${m.round()} m' : '${km(m)} km';
}
