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
  });

  final SyncQueue queue;
  final RideSyncApi api;
  final DateTime Function() now;
  final int batchSize;

  /// Safety stop per pass; the next trigger continues.
  final int maxRequests;

  static const inflightTimeout = Duration(minutes: 2);

  Future<SyncRun> run(String userId) async {
    await queue.claimUnowned(userId);
    await queue.resetInflight(olderThan: now().subtract(inflightTimeout));

    var requests = 0;
    var points = 0;
    while (requests < maxRequests) {
      final ride = await queue.nextRide(userId);
      if (ride == null) break;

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
        ack = await api.upload(SyncQueue.ridePayload(ride), [
          for (final p in batch) SyncQueue.pointPayload(p),
        ]);
      } catch (_) {
        await queue.release(batch.map((p) => p.id));
        rethrow;
      }
      requests++;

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
      if (missing.isNotEmpty) {
        await queue.release(missing);
        throw SyncProtocolException(missing.length);
      }
    }
    return SyncRun(requests: requests, points: points);
  }
}
