/// Where a location fix came from. Stored with every point (`source` column).
enum LocationSource {
  phone('phone'),
  replay('replay'),
  repsiHw('repsi_hw'),

  /// Imported from an activity file (FIT from a Garmin, ADR-028).
  file('file');

  const LocationSource(this.wireName);
  final String wireName;
}

/// One raw fix from any [LocationSource]. Immutable, UTC timestamps.
class LocationSample {
  const LocationSample({
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.timestampUtc,
    required this.source,
    this.altitudeM,
    this.speedMps,
    this.headingDeg,
    this.isMocked = false,
  });

  final double lat;
  final double lng;
  final double accuracyM;
  final DateTime timestampUtc;
  final LocationSource source;
  final double? altitudeM;
  final double? speedMps;
  final double? headingDeg;

  /// True when the OS reports a mock location (rejected outside dev builds).
  final bool isMocked;

  @override
  String toString() =>
      'LocationSample($lat,$lng ±${accuracyM.toStringAsFixed(1)}m @ ${timestampUtc.toIso8601String()} ${source.wireName})';
}
