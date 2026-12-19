/// What a rider writes in the log of a ride (ADR-022).
enum LogKind {
  checkpoint('Checkpoint'),
  breakStart('Break starts'),
  breakEnd('Riding again'),
  incident('Incident'),
  witness('Witness');

  const LogKind(this.label);
  final String label;
}

/// One line of the log book. Times are UTC.
class LogEntry {
  const LogEntry({
    required this.id,
    required this.kind,
    required this.at,
    required this.distanceM,
    this.lat,
    this.lng,
    this.accuracyM,
    this.place = '',
    this.note = '',
    this.witnessName = '',
    this.witnessContact = '',
  });

  final String id;
  final LogKind kind;
  final DateTime at;

  /// Ridden since the start when it was written.
  final double distanceM;
  final double? lat;
  final double? lng;
  final double? accuracyM;
  final String place;
  final String note;
  final String witnessName;
  final String witnessContact;

  bool get hasPosition => lat != null && lng != null;
}
