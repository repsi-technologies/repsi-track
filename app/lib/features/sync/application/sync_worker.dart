import '../../../core/db/app_database.dart';
import '../data/sync_queue.dart';
import '../domain/sync_models.dart';

/// One upload pass: drains the queue ride by ride, oldest first, in batches
/// of [batchSize] points. Throws on the first failed request after putting
/// that batch back to pending; the caller decides when to retry.
class SyncWorker {
  SyncWorker({
    required this.queue,
    required this.api,
    required this.now,
    this.batchSize = 500,
    this.maxRequests = 200,
    this.liveSummary,
    this.livePhone,
  });

  final SyncQueue queue;
  final RideSyncApi api;
  final DateTime Function() now;
  final int batchSize;

  /// Safety stop per pass; the next trigger continues.
  final int maxRequests;

  /// Summary so far of the ride being recorded; null for any other ride.
  final Map<String, Object?>? Function(String rideId)? liveSummary;

  /// Battery and arrival time of that ride, while a live link shows them.
  final Map<String, Object?>? Function(String rideId)? livePhone;

  static const inflightTimeout = Duration(minutes: 2);

  /// With [live], a pass every few seconds, points recorded during the upload
  /// wait for the next pass. Sending them at once would mean two requests per
  /// pass, which is all the server allows (30 a minute).
  Future<SyncRun> run(String userId, {bool live = false}) async {
    await queue.claimUnowned(userId);
    await queue.resetInflight(olderThan: now().subtract(inflightTimeout));

    var requests = 0;
    var points = 0;
    final followed = <String, bool?>{};
    final signals = <Map<String, dynamic>>[];
    LocalRide? emptied;
    while (requests < maxRequests) {
      final ride = await queue.nextRide(userId);
      if (ride == null) break;
      // A pause or the end of the ride doesn't wait.
      if (live && ride.id == emptied?.id && ride.status == emptied?.status) {
        break;
      }

      if (ride.status == RideStatus.discarded) {
        // The server drops the whole track; no need to send its points.
        await api.upload(SyncQueue.ridePayload(ride), const []);
        requests++;
        await queue.purge(ride.id);
        continue;
      }

      final batch = await queue.takeBatch(ride.id, now(), limit: batchSize);
      final SyncAck ack;
      try {
        ack = await api.upload(_payload(ride), [
          for (final p in batch) SyncQueue.pointPayload(p),
        ]);
      } catch (_) {
        await queue.release(batch.map((p) => p.id));
        rethrow;
      }
      requests++;
      followed[ride.id] = ack.followed;
      signals.addAll(ack.signals);

      final done = ack.done;
      final handled = [
        for (final p in batch)
          if (done.contains(p.id)) p.id,
      ];
      final missing = [
        for (final p in batch)
          if (!done.contains(p.id)) p.id,
      ];
      await queue.ack(handled);
      points += handled.length;
      await queue.markSynced(ride.id, ride.updatedAt);
      if (batch.length < batchSize) emptied = ride;
      if (missing.isNotEmpty) {
        await queue.release(missing);
        throw SyncProtocolException(missing.length);
      }
    }
    return SyncRun(
      requests: requests,
      points: points,
      followed: followed,
      signals: signals,
    );
  }

  /// Sends the ride without points, so people following it can tell a rider
  /// who stands still from one whose phone has lost its signal.
  Future<SyncRun> touch(String rideId) async {
    final ride = await queue.ride(rideId);
    if (ride == null) return const SyncRun();
    final ack = await api.upload(_payload(ride), const []);
    return SyncRun(
      requests: 1,
      followed: {rideId: ack.followed},
      signals: ack.signals,
    );
  }

  Map<String, Object?> _payload(LocalRide r) => SyncQueue.ridePayload(
    r,
    live: liveSummary?.call(r.id),
    phone: livePhone?.call(r.id),
  );
}
