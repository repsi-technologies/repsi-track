import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/ids.dart';
import '../../sync/application/sync_controller.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../tracking/domain/location_sample.dart';
import '../../tracking/domain/ride_metrics.dart';
import '../../tracking/domain/ride_summary.dart';
import '../../tracking/domain/track_point.dart';
import '../domain/fit_decoder.dart';
import '../domain/gpx_decoder.dart';

/// Why a file wasn't imported, in the rider's words.
class RideImportException implements Exception {
  const RideImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

final rideImporterProvider = Provider<RideImporter>(RideImporter.new);

/// Turns a FIT or GPX file, or a zip with one inside, into a finished ride on
/// this phone (ADR-028, ADR-029). From there it is a ride like any other:
/// stored in Drift first, uploaded by the sync worker, hidden start and finish
/// on links and for other riders.
class RideImporter {
  RideImporter(this._ref);
  final Ref _ref;

  /// The files have no accuracy per point; watch GPS is usually this good.
  static const assumedAccuracyM = 5.0;

  /// The same ride recorded by the phone and the watch never starts on the
  /// same second.
  static const sameRideWithin = Duration(minutes: 2);

  /// Far above any ride; stops a file that unpacks to something huge.
  static const maxBytes = 60 * 1024 * 1024;

  static const _noTrack = RideImportException(
    'This activity has no GPS track (indoor or trainer rides have none).',
  );
  static const _notARide = RideImportException(
    'This activity isn\'t a bike ride.',
  );
  static const _damaged = RideImportException('The file looks damaged.');
  static const _unknown = RideImportException(
    'That isn\'t a FIT or GPX activity file REPSI can read.',
  );

  /// Returns the new ride's id.
  Future<String> import(Uint8List bytes, {String? bikeId}) async {
    final parts = _read(_unzipped(bytes));
    final user = _ref.read(currentUserIdProvider);
    final store = _ref.read(localRideStoreProvider);
    final start = parts.first.first.timestampUtc;
    final end = parts.last.last.timestampUtc;
    if (await store.hasRideStartedNear(user, start, slack: sameRideWithin)) {
      throw const RideImportException('This ride is already in REPSI.');
    }

    final metrics = RideMetrics();
    final pauses = <PauseSpan>[];
    for (final part in parts) {
      final last = metrics.last;
      if (last != null) {
        pauses.add(
          PauseSpan(
            last.timeUtc.add(const Duration(milliseconds: 1)),
            part.first.timestampUtc,
          ),
        );
      }
      for (final (i, s) in part.indexed) {
        metrics.add(
          TrackPoint.fromSample(s),
          newSegment: i == 0 && last != null,
        );
      }
    }
    final summary = RideSummary(
      distanceM: metrics.distanceM,
      movingTime: metrics.movingTime,
      elapsedTime: activeTime(start, end, pauses),
      avgSpeedMps: metrics.avgSpeedMps,
      maxSpeedMps: metrics.maxSpeedMps,
      elevationGainM: metrics.elevationGainM,
      elevationLossM: metrics.elevationLossM,
      pointCount: metrics.pointCount,
      caloriesKcal: estimateCalories(
        weightKg: _ref.read(riderWeightProvider),
        distanceM: metrics.distanceM,
        movingTime: metrics.movingTime,
      ),
    );

    final id = newId();
    await store.createRide(
      id: id,
      startedAt: start,
      userId: user,
      bikeId: bikeId,
    );
    await store.insertPoints(id, [for (final p in parts) ...p]);
    await store.finish(id, endedAt: end, pauses: pauses, summary: summary);
    unawaited(_ref.read(syncControllerProvider.notifier).syncNow());
    return id;
  }

  /// Garmin Connect's "Export Original" is a zip with the FIT file in it.
  static Uint8List _unzipped(Uint8List bytes) {
    if (bytes.length > maxBytes) throw _unknown;
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) return bytes;
    try {
      for (final f in ZipDecoder().decodeBytes(bytes)) {
        final name = f.name.toLowerCase();
        if (!f.isFile || !(name.endsWith('.fit') || name.endsWith('.gpx'))) {
          continue;
        }
        if (f.size > maxBytes) throw _unknown;
        return f.readBytes() ?? (throw _damaged);
      }
    } on RideImportException {
      rethrow;
    } catch (_) {
      throw _damaged;
    }
    throw _unknown;
  }

  /// The recorded stretches, none empty and at least two points in all.
  static List<List<LocationSample>> _read(Uint8List bytes) {
    try {
      final parts = _isFit(bytes) ? _fit(bytes) : _gpx(bytes);
      if (parts.fold(0, (n, p) => n + p.length) < 2) throw _noTrack;
      return parts;
    } on RideImportException {
      rethrow;
    } on FitFormatException {
      throw _unknown;
    } on GpxFormatException {
      throw _unknown;
    } catch (_) {
      throw _damaged;
    }
  }

  static bool _isFit(Uint8List b) =>
      b.length >= 12 && String.fromCharCodes(b.sublist(8, 12)) == '.FIT';

  static List<List<LocationSample>> _fit(Uint8List bytes) {
    final fit = decodeFit(bytes);
    if (fit.points.length < 2) throw _noTrack;
    if (!fit.isCycling) throw _notARide;
    return [
      [
        for (final p in fit.points)
          _sample(p.timeUtc, p.lat, p.lng, p.altitudeM, p.speedMps),
      ],
    ];
  }

  static List<List<LocationSample>> _gpx(Uint8List bytes) {
    final gpx = decodeGpx(utf8.decode(bytes, allowMalformed: true));
    if (!gpx.isCycling) throw _notARide;
    if (gpx.pointCount < 2) {
      if (!gpx.hasTrack) throw _noTrack;
      throw const RideImportException(
        'This file is a planned route without times, not a ride.',
      );
    }
    return [
      for (final s in gpx.segments)
        [for (final p in s) _sample(p.timeUtc, p.lat, p.lng, p.altitudeM)],
    ];
  }

  static LocationSample _sample(
    DateTime t,
    double lat,
    double lng, [
    double? altitudeM,
    double? speedMps,
  ]) => LocationSample(
    lat: lat,
    lng: lng,
    accuracyM: assumedAccuracyM,
    timestampUtc: t,
    source: LocationSource.file,
    altitudeM: altitudeM,
    speedMps: speedMps,
  );
}
