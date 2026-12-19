import '../../tracking/domain/track_point.dart';
import 'log_entry.dart';
import 'ride_evidence.dart';

/// The files of an evidence export. Each comes in small pieces: a ride across
/// India is some 300,000 points, too much for one string.

const _appName = 'REPSI TRACK';

/// "2026-12-19T06:00:00Z", the form GPX and KML readers agree on.
String _utc(DateTime t) =>
    '${t.toUtc().toIso8601String().split('.').first.replaceAll('Z', '')}Z';

/// XML text without the control characters XML 1.0 forbids.
String _x(String s) => s
    .replaceAll(RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _deg(double v) => v.toStringAsFixed(7);
String _km(double m) => (m / 1000).toStringAsFixed(2);

String _hms(Duration d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.inHours}:${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}';
}

String _entryName(LogEntry e) =>
    e.place.isEmpty ? e.kind.label : '${e.kind.label}: ${e.place}';

String _entryText(LogEntry e) => [
  '${_km(e.distanceM)} km',
  if (e.note.isNotEmpty) e.note,
  if (e.witnessName.isNotEmpty) 'Witness: ${e.witnessName}',
  if (e.witnessContact.isNotEmpty) 'Contact: ${e.witnessContact}',
].join('. ');

/// GPX 1.1: log entries with a position as waypoints, then the track.
Iterable<String> gpxFile(RideEvidence r) sync* {
  yield '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<gpx version="1.1" creator="$_appName" '
      'xmlns="http://www.topografix.com/GPX/1/1" '
      'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
      'xsi:schemaLocation="http://www.topografix.com/GPX/1/1 '
      'http://www.topografix.com/GPX/1/1/gpx.xsd">\n'
      '<metadata><name>${_x(r.title)}</name>'
      '<time>${_utc(r.startedAt)}</time></metadata>\n';
  String point(String tag, TrackPoint p, [String more = '']) =>
      '<$tag lat="${_deg(p.lat)}" lon="${_deg(p.lng)}">'
      '${p.altitudeM == null ? '' : '<ele>${p.altitudeM!.toStringAsFixed(1)}</ele>'}'
      '<time>${_utc(p.timeUtc)}</time>$more</$tag>\n';
  if (r.points.isNotEmpty) {
    yield point('wpt', r.points.first, '<name>Start</name>');
  }
  for (final e in r.log.where((e) => e.hasPosition)) {
    yield '<wpt lat="${_deg(e.lat!)}" lon="${_deg(e.lng!)}">'
        '<time>${_utc(e.at)}</time><name>${_x(_entryName(e))}</name>'
        '<desc>${_x(_entryText(e))}</desc>'
        '<type>${_x(e.kind.label)}</type></wpt>\n';
  }
  if (r.points.isNotEmpty && r.finished) {
    yield point('wpt', r.points.last, '<name>Finish</name>');
  }
  yield '<trk><name>${_x(r.title)}</name>\n';
  for (var s = 0; s < r.segmentStarts.length; s++) {
    yield '<trkseg>\n';
    final (from, to) = _segment(r, s);
    for (var i = from; i < to; i++) {
      yield point('trkpt', r.points[i]);
    }
    yield '</trkseg>\n';
  }
  yield '</trk>\n</gpx>\n';
}

/// KML 2.2 for Google Earth: placemarks for the log and `gx:Track`, which
/// keeps the time of every point.
Iterable<String> kmlFile(RideEvidence r) sync* {
  yield '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<kml xmlns="http://www.opengis.net/kml/2.2" '
      'xmlns:gx="http://www.google.com/kml/ext/2.2">\n'
      '<Document><name>${_x(r.title)}</name>\n'
      '<Style id="ride"><LineStyle><color>ff245af1</color><width>4</width>'
      '</LineStyle></Style>\n';
  String mark(String name, String text, DateTime t, double lat, double lng) =>
      '<Placemark><name>${_x(name)}</name>'
      '<description>${_x(text)}</description>'
      '<TimeStamp><when>${_utc(t)}</when></TimeStamp>'
      '<Point><coordinates>${_deg(lng)},${_deg(lat)}</coordinates></Point>'
      '</Placemark>\n';
  if (r.points.isNotEmpty) {
    final p = r.points.first;
    yield mark('Start', '', p.timeUtc, p.lat, p.lng);
  }
  for (final e in r.log.where((e) => e.hasPosition)) {
    yield mark(_entryName(e), _entryText(e), e.at, e.lat!, e.lng!);
  }
  if (r.points.isNotEmpty && r.finished) {
    final p = r.points.last;
    yield mark('Finish', '', p.timeUtc, p.lat, p.lng);
  }
  yield '<Placemark><name>Route</name><styleUrl>#ride</styleUrl>'
      '<gx:MultiTrack><gx:interpolate>0</gx:interpolate>\n';
  for (var s = 0; s < r.segmentStarts.length; s++) {
    final (from, to) = _segment(r, s);
    // One height for the whole ride: a track can't mix points with and
    // without, and 0 clamps to the ground anyway.
    yield '<gx:Track>\n';
    for (var i = from; i < to; i++) {
      yield '<when>${_utc(r.points[i].timeUtc)}</when>\n';
    }
    for (var i = from; i < to; i++) {
      final p = r.points[i];
      yield '<gx:coord>${_deg(p.lng)} ${_deg(p.lat)} '
          '${(p.altitudeM ?? 0).toStringAsFixed(1)}</gx:coord>\n';
    }
    yield '</gx:Track>\n';
  }
  yield '</gx:MultiTrack></Placemark>\n</Document></kml>\n';
}

(int, int) _segment(RideEvidence r, int s) => (
  r.segmentStarts[s],
  s + 1 < r.segmentStarts.length ? r.segmentStarts[s + 1] : r.points.length,
);

/// The log book as a spreadsheet: totals, days, then everything that happened
/// in order of time, with room for signatures.
Iterable<String> logBookFile(RideEvidence r) sync* {
  // So that Excel reads names in any script.
  yield '\uFEFF';
  String date(DateTime t) => r.local(t).toIso8601String().substring(0, 10);
  String time(DateTime t) => r.local(t).toIso8601String().substring(11, 19);
  String at(DateTime t) => '${date(t)} ${time(t)}';
  final o = r.utcOffset.inMinutes;
  final zone =
      'UTC${o < 0 ? '-' : '+'}${(o.abs() ~/ 60).toString().padLeft(2, '0')}:${(o.abs() % 60).toString().padLeft(2, '0')}';

  yield _row(['LOG BOOK', r.title]);
  yield _row(['Recorded with', '$_appName (phone GPS)']);
  yield _row(['Ride ID', r.rideId]);
  yield _row(['Times are', zone]);
  yield _row(['Start', at(r.startedAt)]);
  yield _row([
    r.finished ? 'Finish' : 'Not finished; exported at',
    at(r.endedAt),
  ]);
  yield _row(['Total elapsed time (h:mm:ss)', _hms(r.elapsed)]);
  yield _row(['  = days', '${r.elapsed.inDays}']);
  yield _row(['Distance (km)', _km(r.distanceM)]);
  yield _row(['Moving time (h:mm:ss)', _hms(r.movingTime)]);
  yield _row(['GPS points', '${r.points.length}']);
  yield _row([
    'Distance is the sum of the straight lines between GPS points, '
        'including across gaps. Nothing is deducted from the elapsed time.',
  ]);

  yield '\r\n';
  yield _row(['DAYS']);
  yield _row([
    'Date',
    'First point',
    'Start latitude',
    'Start longitude',
    'Last point',
    'End latitude',
    'End longitude',
    'Distance (km)',
    'Total (km)',
    'Moving time',
  ]);
  var total = 0.0;
  for (final d in r.days) {
    total += d.distanceM;
    yield _row([
      d.day.toIso8601String().substring(0, 10),
      time(d.first.timeUtc),
      _deg(d.first.lat),
      _deg(d.first.lng),
      time(d.last.timeUtc),
      _deg(d.last.lat),
      _deg(d.last.lng),
      _km(d.distanceM),
      _km(total),
      _hms(d.movingTime),
    ]);
  }

  yield '\r\n';
  yield _row(['LOG']);
  yield _row([
    'Date',
    'Time',
    'What',
    'Place',
    'Latitude',
    'Longitude',
    'Distance (km)',
    'Duration',
    'Note',
    'Witness name',
    'Witness contact',
    'Witness signature',
  ]);
  final lines = <(DateTime, List<String>)>[
    for (final e in r.log)
      (
        e.at,
        [
          e.kind.label,
          e.place,
          e.hasPosition ? _deg(e.lat!) : '',
          e.hasPosition ? _deg(e.lng!) : '',
          _km(e.distanceM),
          '',
          e.note,
          e.witnessName,
          e.witnessContact,
          '',
        ],
      ),
    for (final s in r.stops)
      (
        s.from.timeUtc,
        [
          'Stop (from GPS)',
          '',
          _deg(s.from.lat),
          _deg(s.from.lng),
          '',
          _hms(s.length),
          'Until ${at(s.to.timeUtc)}',
          '',
          '',
          '',
        ],
      ),
    for (final g in r.gaps)
      (
        g.from.timeUtc,
        [
          'No GPS points',
          '',
          _deg(g.from.lat),
          _deg(g.from.lng),
          '',
          _hms(g.length),
          'Until ${at(g.to.timeUtc)}, ${_km(g.movedM)} km away in a straight line',
          '',
          '',
          '',
        ],
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  for (final (t, cells) in lines) {
    yield _row([date(t), time(t), ...cells]);
  }
}

String _row(List<String> cells) => '${cells.map(_cell).join(',')}\r\n';

/// Quoted where needed, and never a formula: names and notes are typed text,
/// and a spreadsheet would run one that starts like a formula.
String _cell(String s) {
  final risky = RegExp(r'^[=+\-@\t\r]').hasMatch(s);
  final plainNumber = RegExp(r'^-?\d+(\.\d+)?$').hasMatch(s);
  final v = risky && !plainNumber ? "'$s" : s;
  return RegExp('[",\r\n]').hasMatch(v) ? '"${v.replaceAll('"', '""')}"' : v;
}
