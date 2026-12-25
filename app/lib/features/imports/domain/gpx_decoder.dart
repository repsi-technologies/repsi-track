import 'package:xml/xml.dart';

/// One recorded point of a GPX track.
typedef GpxPoint = ({
  DateTime timeUtc,
  double lat,
  double lng,
  double? altitudeM,
});

/// What a GPX file holds that REPSI uses.
class GpxActivity {
  const GpxActivity({required this.segments, this.type, this.hasTrack = true});

  /// Recorded stretches in time order. Between two of them recording was
  /// stopped or the signal was lost. Never contains an empty one.
  final List<List<GpxPoint>> segments;

  /// The track's `type`, as the app that wrote it put it; often missing.
  final String? type;

  /// The file has track points, though maybe without times.
  final bool hasTrack;

  int get pointCount => segments.fold(0, (n, s) => n + s.length);

  /// False only when the file names another sport.
  bool get isCycling =>
      type == null ||
      !RegExp(
        'run|walk|hik|swim|row|ski|skat|kayak|sail',
        caseSensitive: false,
      ).hasMatch(type!);
}

class GpxFormatException implements Exception {
  const GpxFormatException(this.message);
  final String message;
  @override
  String toString() => 'GpxFormatException: $message';
}

/// Reads the recorded track out of a GPX file, as exported by Samsung Health,
/// Garmin Connect and most others (ADR-029). Points without a time or a valid
/// position are left out: a planned route has no times and isn't a ride.
GpxActivity decodeGpx(String text) {
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(text);
  } on XmlException catch (e) {
    throw GpxFormatException(e.message);
  }
  final root = doc.rootElement;
  if (root.localName != 'gpx') throw const GpxFormatException('not GPX');

  String? type;
  var hasTrack = false;
  final segments = <List<GpxPoint>>[];
  for (final trk in _children(root, 'trk')) {
    type ??= _text(trk, 'type');
    for (final seg in _children(trk, 'trkseg')) {
      final points = <GpxPoint>[];
      for (final p in _children(seg, 'trkpt')) {
        hasTrack = true;
        final lat = double.tryParse(p.getAttribute('lat') ?? '');
        final lng = double.tryParse(p.getAttribute('lon') ?? '');
        final time = _time(_text(p, 'time'));
        if (lat == null || lng == null || time == null) continue;
        if (!(lat.abs() <= 90 && lng.abs() <= 180)) continue;
        final ele = double.tryParse(_text(p, 'ele') ?? '');
        points.add((
          timeUtc: time,
          lat: lat,
          lng: lng,
          altitudeM: ele != null && ele.isFinite ? ele : null,
        ));
      }
      if (points.isEmpty) continue;
      points.sort((a, b) => a.timeUtc.compareTo(b.timeUtc));
      segments.add(points);
    }
  }
  segments.sort((a, b) => a.first.timeUtc.compareTo(b.first.timeUtc));
  return GpxActivity(segments: segments, type: type, hasTrack: hasTrack);
}

Iterable<XmlElement> _children(XmlElement e, String name) =>
    e.childElements.where((c) => c.localName == name);

String? _text(XmlElement e, String name) {
  final t = _children(e, name).firstOrNull?.innerText.trim();
  return t == null || t.isEmpty ? null : t;
}

/// GPX times are UTC, also when the app forgot the "Z".
DateTime? _time(String? s) {
  final t = s == null ? null : DateTime.tryParse(s);
  if (t == null || t.isUtc) return t;
  return DateTime.utc(
    t.year,
    t.month,
    t.day,
    t.hour,
    t.minute,
    t.second,
    t.millisecond,
  );
}
