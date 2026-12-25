import 'dart:math' as math;

import '../../../core/models/geo_point.dart';
import '../../../core/utils/geo.dart';

/// The forecast for one hour at one place.
class WeatherHour {
  const WeatherHour({
    required this.at,
    required this.tempC,
    required this.windMps,
    required this.windFromDeg,
    this.rainMm,
  });

  factory WeatherHour.fromJson(Map<String, dynamic> j) => WeatherHour(
    at: DateTime.parse(j['at'] as String).toUtc(),
    tempC: (j['temp_c'] as num).toDouble(),
    windMps: (j['wind_mps'] as num).toDouble(),
    windFromDeg: (j['wind_from_deg'] as num).toDouble(),
    rainMm: (j['rain_mm'] as num?)?.toDouble(),
  );

  final DateTime at;
  final double tempC;
  final double windMps;

  /// Where the wind comes from: 0 north, 90 east.
  final double windFromDeg;

  /// Expected within the hour; null when the forecast doesn't say.
  final double? rainMm;

  bool get wet => (rainMm ?? 0) >= 0.2;
}

/// A place the rider will be at, and when.
class WeatherStop {
  const WeatherStop({
    required this.at,
    required this.point,
    this.km,
    this.headingDeg,
  });
  final DateTime at;
  final GeoPoint point;

  /// Along the route from here; null when just staying around.
  final int? km;

  /// Which way the route goes there; null without a route.
  final double? headingDeg;
}

/// A stop with its forecast.
typedef StopWeather = ({WeatherStop stop, WeatherHour hour});

/// An easy touring pace, to guess when the rider gets where.
const touringMps = 18 / 3.6;

/// The next hours: along [route] from [startM] on, or around [here] when
/// there's no route.
List<WeatherStop> weatherStops({
  required GeoPoint here,
  required DateTime now,
  List<GeoPoint> route = const [],
  double startM = 0,
}) {
  if (route.length < 2) {
    return [
      for (var h = 0; h < 4; h++)
        WeatherStop(
          at: now.add(Duration(hours: h)),
          point: here,
        ),
    ];
  }
  var left = 0.0;
  for (var i = 1; i < route.length; i++) {
    left += _between(route[i - 1], route[i]);
  }
  left -= startM;
  // Four stops, an hour apart, or closer together on a short route.
  final step = math.min(touringMps * 3600, math.max(left, 0) / 4);
  return [
    for (var n = 0; n < 4; n++)
      if (_at(route, startM + n * step) case (final point, final heading))
        WeatherStop(
          at: now.add(Duration(seconds: (n * step / touringMps).round())),
          point: point,
          km: (n * step / 1000).round(),
          headingDeg: heading,
        ),
  ];
}

double _between(GeoPoint a, GeoPoint b) =>
    haversineM(a.lat, a.lng, b.lat, b.lng);

/// The point [m] metres along, and the way the next 5 km go: one bend isn't
/// the direction of the ride.
(GeoPoint, double) _at(List<GeoPoint> line, double m) {
  GeoPoint point(double want) {
    var gone = 0.0;
    for (var i = 1; i < line.length; i++) {
      final d = _between(line[i - 1], line[i]);
      if (gone + d >= want && d > 0) {
        final f = (want - gone) / d;
        return GeoPoint(
          line[i - 1].lat + (line[i].lat - line[i - 1].lat) * f,
          line[i - 1].lng + (line[i].lng - line[i - 1].lng) * f,
        );
      }
      gone += d;
    }
    return line.last;
  }

  final a = point(m);
  final b = point(m + 5000);
  final ahead = a == b ? point(math.max(0, m - 5000)) : b;
  return (
    a,
    a == b
        ? bearingDeg(ahead.lat, ahead.lng, a.lat, a.lng)
        : bearingDeg(a.lat, a.lng, ahead.lat, ahead.lng),
  );
}

/// The forecast closest in time to each stop. [places] holds one list of
/// hours per stop.
List<StopWeather> matchWeather(
  List<WeatherStop> stops,
  List<List<WeatherHour>> places,
) => [
  for (var i = 0; i < stops.length && i < places.length; i++)
    if (places[i].isNotEmpty)
      (
        stop: stops[i],
        hour: places[i].reduce(
          (a, b) =>
              a.at.difference(stops[i].at).abs() <=
                  b.at.difference(stops[i].at).abs()
              ? a
              : b,
        ),
      ),
];

/// "Headwind 18 km/h", or "Wind 18 km/h from the west" without a route.
String windWords(WeatherHour h, double? headingDeg) {
  final kmh = (h.windMps * 3.6).round();
  if (kmh < 5) return 'Hardly any wind';
  if (headingDeg == null) {
    const names = [
      'north',
      'north-east',
      'east',
      'south-east',
      'south',
      'south-west',
      'west',
      'north-west',
    ];
    return 'Wind $kmh km/h from the ${names[(h.windFromDeg / 45).round() % 8]}';
  }
  final off = headingDiffDeg(headingDeg, h.windFromDeg);
  final kind = off <= 50
      ? 'Headwind'
      : off >= 130
      ? 'Tailwind'
      : 'Crosswind';
  return '$kind $kmh km/h';
}

String rainWords(WeatherHour h) => switch (h.rainMm) {
  null => 'Rain unknown',
  < 0.2 => 'Dry',
  < 1 => 'Light rain',
  < 4 => 'Rain',
  _ => 'Heavy rain',
};
