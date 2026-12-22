import 'dart:async';
import 'dart:typed_data';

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

/// Why a file wasn't imported, in the rider's words.
class FitImportException implements Exception {
  const FitImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

final fitImporterProvider = Provider<FitImporter>(FitImporter.new);

/// Turns a FIT file into a finished ride on this phone (ADR-028). From
/// there it is a ride like any other: stored in Drift first, uploaded by
/// the sync worker, hidden start and finish on links and for other riders.
class FitImporter {
  FitImporter(this._ref);
  final Ref _ref;

  /// A FIT file has no accuracy per point; Garmin GPS is usually this good.
  static const assumedAccuracyM = 5.0;

  /// Returns the new ride's id.
  Future<String> import(Uint8List bytes, {String? bikeId}) async {
    final FitActivity fit;
    try {
      fit = decodeFit(bytes);
    } on FitFormatException {
      throw const FitImportException(
        'That isn\'t a FIT activity file REPSI can read.',
      );
    } catch (_) {
      throw const FitImportException('The file looks damaged.');
    }
    if (fit.points.length < 2) {
      throw const FitImportException(
        'This activity has no GPS track (indoor or trainer rides have none).',
      );
    }
    if (!fit.isCycling) {
      throw const FitImportException('This activity isn\'t a bike ride.');
    }
    final store = _ref.read(localRideStoreProvider);
    final user = _ref.read(currentUserIdProvider);
    final start = fit.points.first.timeUtc;
    final end = fit.points.last.timeUtc;
    if (await store.hasRideStartedNear(user, start)) {
      throw const FitImportException('This ride is already in REPSI.');
    }

    final samples = [
      for (final p in fit.points)
        LocationSample(
          lat: p.lat,
          lng: p.lng,
          accuracyM: assumedAccuracyM,
          timestampUtc: p.timeUtc,
          source: LocationSource.file,
          altitudeM: p.altitudeM,
          speedMps: p.speedMps,
        ),
    ];
    final metrics = RideMetrics();
    for (final s in samples) {
      metrics.add(
        TrackPoint(
          lat: s.lat,
          lng: s.lng,
          timeUtc: s.timestampUtc,
          accuracyM: s.accuracyM,
          altitudeM: s.altitudeM,
          speedMps: s.speedMps,
        ),
      );
    }
    final summary = RideSummary(
      distanceM: metrics.distanceM,
      movingTime: metrics.movingTime,
      elapsedTime: end.difference(start),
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
    await store.insertPoints(id, samples);
    await store.finish(id, endedAt: end, pauses: const [], summary: summary);
    unawaited(_ref.read(syncControllerProvider.notifier).syncNow());
    return id;
  }
}
