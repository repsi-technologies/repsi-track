import 'dart:io';

import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../tracking/data/local_ride_store.dart';
import '../domain/evidence_files.dart';
import '../domain/log_entry.dart';
import '../domain/ride_evidence.dart';

enum EvidenceFormat {
  gpx('GPX', 'gpx', 'application/gpx+xml'),
  kml('KML', 'kml', 'application/vnd.google-earth.kml+xml'),
  logBook('Log book', 'csv', 'text/csv');

  const EvidenceFormat(this.label, this.extension, this.mimeType);
  final String label;
  final String extension;
  final String mimeType;
}

/// The ride log, and the files made from a ride (ADR-022).
class EvidenceStore {
  EvidenceStore(this._db);
  final AppDatabase _db;

  Future<void> addEntry(String rideId, LogEntry e) => _db
      .into(_db.localLogEntries)
      .insert(
        LocalLogEntriesCompanion.insert(
          id: e.id,
          rideId: rideId,
          kind: e.kind,
          at: e.at,
          distanceM: e.distanceM,
          lat: Value(e.lat),
          lng: Value(e.lng),
          accuracyM: Value(e.accuracyM),
          place: Value(e.place),
          note: Value(e.note),
          witnessName: Value(e.witnessName),
          witnessContact: Value(e.witnessContact),
        ),
      );

  SimpleSelectStatement<$LocalLogEntriesTable, LocalLogEntry> _entries(
    String rideId,
  ) => _db.select(_db.localLogEntries)
    ..where((e) => e.rideId.equals(rideId))
    ..orderBy([(e) => OrderingTerm.asc(e.at), (e) => OrderingTerm.asc(e.id)]);

  Stream<List<LogEntry>> watchLog(String rideId) =>
      _entries(rideId).map(_entry).watch();

  static LogEntry _entry(LocalLogEntry r) => LogEntry(
    id: r.id,
    kind: r.kind,
    at: r.at.toUtc(),
    distanceM: r.distanceM,
    lat: r.lat,
    lng: r.lng,
    accuracyM: r.accuracyM,
    place: r.place,
    note: r.note,
    witnessName: r.witnessName,
    witnessContact: r.witnessContact,
  );

  /// Reads a ride, finished or still going. Null when it isn't on this phone.
  Future<RideEvidence?> evidence(
    String rideId, {
    required DateTime now,
    required Duration utcOffset,
  }) async {
    final ride = await (_db.select(
      _db.localRides,
    )..where((r) => r.id.equals(rideId))).getSingleOrNull();
    if (ride == null) return null;
    final started = ride.startedAt.toUtc();
    return RideEvidence(
      rideId: rideId,
      title: ride.attempt ?? 'Ride ${_date(started.add(utcOffset))}',
      startedAt: started,
      endedAt: ride.endedAt?.toUtc() ?? now.toUtc(),
      finished: ride.status == RideStatus.finished,
      points: await LocalRideStore(_db).points(rideId),
      log: await _entries(rideId).map(_entry).get(),
      pauses: LocalRideStore.decodePauses(ride.pausesJson),
      utcOffset: utcOffset,
    );
  }

  static String _date(DateTime t) => t.toIso8601String().substring(0, 10);

  static Iterable<String> pieces(RideEvidence r, EvidenceFormat format) =>
      switch (format) {
        EvidenceFormat.gpx => gpxFile(r),
        EvidenceFormat.kml => kmlFile(r),
        EvidenceFormat.logBook => logBookFile(r),
      };

  static String fileName(RideEvidence r, EvidenceFormat format) {
    final name = r.title
        .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final short = name.length > 60 ? name.substring(0, 60) : name;
    final stamp = r.endedAt.toUtc().toIso8601String().substring(0, 16);
    return '${short.isEmpty ? 'ride' : short}'
        '-${stamp.replaceAll(RegExp('[-:]'), '')}Z.${format.extension}';
  }

  /// Writes the file piece by piece into [dir], with pauses so the app stays
  /// responsive and recording goes on during a large export.
  Future<File> write(
    RideEvidence r,
    EvidenceFormat format,
    Directory dir,
  ) async {
    final file = File('${dir.path}/${fileName(r, format)}');
    final out = file.openWrite();
    try {
      final buffer = StringBuffer();
      for (final piece in pieces(r, format)) {
        buffer.write(piece);
        if (buffer.length > 64 * 1024) {
          out.write(buffer);
          buffer.clear();
          await out.flush();
        }
      }
      out.write(buffer);
      await out.flush();
    } finally {
      await out.close();
    }
    return file;
  }
}
