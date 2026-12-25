import 'dart:typed_data';

/// One GPS point of a FIT activity.
class FitPoint {
  const FitPoint({
    required this.timeUtc,
    required this.lat,
    required this.lng,
    this.altitudeM,
    this.speedMps,
  });
  final DateTime timeUtc;
  final double lat;
  final double lng;
  final double? altitudeM;
  final double? speedMps;
}

/// What a FIT file holds that REPSI uses.
class FitActivity {
  const FitActivity({required this.points, this.sport, this.subSport});
  final List<FitPoint> points;

  /// FIT `sport` enum of the first session: 2 = cycling; null if absent.
  final int? sport;
  final int? subSport;

  bool get isCycling => sport == null || sport == 2;
}

class FitFormatException implements Exception {
  const FitFormatException(this.message);
  final String message;
  @override
  String toString() => 'FitFormatException: $message';
}

/// Reads the GPS track out of a FIT file (Garmin's activity format), as
/// exported from Garmin Connect or copied off a device (ADR-028).
///
/// Only what REPSI needs: `record` messages (time, position, altitude,
/// speed) and the sport of the `session`. Follows the public FIT protocol:
/// definition and data messages, compressed timestamps, both byte orders,
/// developer fields (skipped). Points without a position are left out.
FitActivity decodeFit(Uint8List bytes) {
  if (bytes.length < 14) throw const FitFormatException('too short');
  final headerSize = bytes[0];
  if (headerSize != 12 && headerSize != 14) {
    throw const FitFormatException('not a FIT header');
  }
  if (String.fromCharCodes(bytes.sublist(8, 12)) != '.FIT') {
    throw const FitFormatException('not a FIT file');
  }
  final data = ByteData.sublistView(bytes);
  final dataSize = data.getUint32(4, Endian.little);
  final end = headerSize + dataSize;
  if (end > bytes.length) throw const FitFormatException('cut off');

  final defs = <int, _Def>{};
  final points = <FitPoint>[];
  int? sport, subSport;
  var lastTimestamp = 0;
  var pos = headerSize;

  while (pos < end) {
    final h = bytes[pos++];
    if (h & 0x80 != 0) {
      // Compressed timestamp header: a data message with a time offset.
      final local = (h >> 5) & 0x03;
      final offset = h & 0x1F;
      var ts = (lastTimestamp & ~0x1F) | offset;
      if (offset < (lastTimestamp & 0x1F)) ts += 0x20;
      lastTimestamp = ts;
      final def = defs[local];
      if (def == null) throw const FitFormatException('undefined message');
      if (pos + def.size > end) throw const FitFormatException('cut off');
      final fields = def.read(data, pos);
      pos += def.size;
      if (def.global == 20) {
        final p = _record(fields, ts);
        if (p != null) points.add(p);
      }
      continue;
    }
    final local = h & 0x0F;
    if (h & 0x40 != 0) {
      // Definition message.
      if (pos + 5 > end) throw const FitFormatException('cut off');
      final endian = bytes[pos + 1] == 1 ? Endian.big : Endian.little;
      final global = data.getUint16(pos + 2, endian);
      final n = bytes[pos + 4];
      pos += 5;
      final fields = <_Field>[];
      for (var i = 0; i < n; i++) {
        fields.add(_Field(bytes[pos], bytes[pos + 1], bytes[pos + 2]));
        pos += 3;
      }
      var devSize = 0;
      if (h & 0x20 != 0) {
        final nd = bytes[pos++];
        for (var i = 0; i < nd; i++) {
          devSize += bytes[pos + 1];
          pos += 3;
        }
      }
      defs[local] = _Def(global, endian, fields, devSize);
      continue;
    }
    final def = defs[local];
    if (def == null) throw const FitFormatException('undefined message');
    if (pos + def.size > end) throw const FitFormatException('cut off');
    final fields = def.read(data, pos);
    pos += def.size;
    final ts = fields[253];
    if (ts != null) lastTimestamp = ts;
    switch (def.global) {
      case 20:
        final p = _record(fields, lastTimestamp);
        if (p != null) points.add(p);
      case 18:
        sport ??= fields[5];
        subSport ??= fields[6];
    }
  }
  points.sort((a, b) => a.timeUtc.compareTo(b.timeUtc));
  return FitActivity(points: points, sport: sport, subSport: subSport);
}

/// FIT time is seconds since 31 December 1989, 00:00 UTC.
final _fitEpoch = DateTime.utc(1989, 12, 31);
const _semicircle = 180 / 2147483648; // 2^31

FitPoint? _record(Map<int, int> f, int ts) {
  final lat = f[0], lng = f[1];
  if (lat == null || lng == null) return null;
  final altRaw = f[78] ?? f[2];
  final spdRaw = f[73] ?? f[6];
  final p = FitPoint(
    timeUtc: _fitEpoch.add(Duration(seconds: ts)),
    lat: lat * _semicircle,
    lng: lng * _semicircle,
    altitudeM: altRaw == null ? null : altRaw / 5 - 500,
    speedMps: spdRaw == null ? null : spdRaw / 1000,
  );
  if (p.lat.abs() > 90 || p.lng.abs() > 180) return null;
  return p;
}

class _Field {
  const _Field(this.num, this.size, this.baseType);
  final int num;
  final int size;
  final int baseType;
}

class _Def {
  _Def(this.global, this.endian, this.fields, this.devSize)
    : size = fields.fold(0, (a, f) => a + f.size) + devSize;
  final int global;
  final Endian endian;
  final List<_Field> fields;
  final int devSize;
  final int size;

  /// Integer fields of up to 4 bytes, as numbers; invalid values left out.
  Map<int, int> read(ByteData d, int at) {
    final out = <int, int>{};
    var p = at;
    for (final f in fields) {
      final v = _int(d, p, f);
      if (v != null) out[f.num] = v;
      p += f.size;
    }
    return out;
  }

  int? _int(ByteData d, int p, _Field f) {
    final t = f.baseType & 0x1F;
    switch (f.size) {
      case 1:
        final v = t == 1 ? d.getInt8(p) : d.getUint8(p);
        return (t == 1 && v == 0x7F) || (t != 1 && v == 0xFF) ? null : v;
      case 2:
        final signed = t == 3;
        final v = signed ? d.getInt16(p, endian) : d.getUint16(p, endian);
        return (signed && v == 0x7FFF) || (!signed && v == 0xFFFF) ? null : v;
      case 4:
        final signed = t == 5;
        final v = signed ? d.getInt32(p, endian) : d.getUint32(p, endian);
        return (signed && v == 0x7FFFFFFF) || (!signed && v == 0xFFFFFFFF)
            ? null
            : v;
      default:
        return null; // strings, arrays, 64-bit values: not used here
    }
  }
}
