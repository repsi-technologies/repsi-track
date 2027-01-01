import '../../../core/models/geo_point.dart';
import '../../../core/utils/geo.dart';
import 'road_note.dart';

/// What a fix brought up.
class Spotted {
  const Spotted({this.ahead = const [], this.passed});

  /// Notes to tell the rider about now, each with the metres to it.
  final List<(RoadNote, double)> ahead;

  /// A note the rider just rode past: the moment to ask if it's still there.
  final RoadNote? passed;
}

/// Finds the notes in front of a rider, fix by fix. It goes by the direction
/// of travel and not by a route, so it works on any ride.
class NoteSpotter {
  /// At 25 km/h this leaves about 40 seconds.
  static const warnM = 300.0;

  /// This close, the rider has seen the place.
  static const _atM = 60.0;

  /// Further away than this, the same note counts as new: the way back.
  static const _forgetM = 1000.0;

  /// GPS wanders by a few metres, so the direction comes from a longer step.
  static const _stepM = 25.0;
  static const _aheadDeg = 45.0;

  GeoPoint? _from;
  double? _heading;
  final _told = <String>{};
  final _at = <String>{};
  final _asked = <String>{};

  /// The rider has just put it there, so there is no need to tell them.
  void noted(String id) {
    _told.add(id);
    _asked.add(id);
  }

  Spotted update(GeoPoint p, Iterable<RoadNote> notes) {
    final from = _from;
    if (from == null) {
      _from = p;
    } else if (haversineM(from.lat, from.lng, p.lat, p.lng) >= _stepM) {
      _heading = bearingDeg(from.lat, from.lng, p.lat, p.lng);
      _from = p;
    }
    final ahead = <(RoadNote, double)>[];
    RoadNote? passed;
    for (final n in notes) {
      // 0.012° is over 1.3 km: everything else is out of reach, and there can
      // be thousands along a saved journey.
      if ((n.at.lat - p.lat).abs() > 0.012) {
        _forget(n.id);
        continue;
      }
      final d = haversineM(p.lat, p.lng, n.at.lat, n.at.lng);
      if (d > _forgetM) {
        _forget(n.id);
        continue;
      }
      if (d <= _atM) {
        _at.add(n.id);
      } else if (d > _atM * 2 && _at.remove(n.id) && _asked.add(n.id)) {
        passed = n;
      }
      final h = _heading;
      if (d > warnM || h == null || _told.contains(n.id)) continue;
      final to = bearingDeg(p.lat, p.lng, n.at.lat, n.at.lng);
      if (d > _atM && headingDiffDeg(h, to) > _aheadDeg) continue;
      _told.add(n.id);
      ahead.add((n, d));
    }
    ahead.sort((a, b) => a.$2.compareTo(b.$2));
    return Spotted(ahead: ahead, passed: passed);
  }

  /// Asked about stays asked about: once per ride is enough.
  void _forget(String id) {
    _told.remove(id);
    _at.remove(id);
  }
}

/// "Dogs in 300 metres." A distance nobody can measure while riding is
/// rounded to 50 m.
String noteAloud(RoadNote n, double metres) {
  final m = (metres / 50).round() * 50;
  final what = switch (n.kind) {
    RoadNoteKind.dogs => 'Dogs',
    RoadNoteKind.badRoad => 'Broken road',
    RoadNoteKind.water => 'Drinking water',
    RoadNoteKind.puncture => 'Puncture shop',
  };
  return m < 50 ? '$what here.' : '$what in $m metres.';
}
