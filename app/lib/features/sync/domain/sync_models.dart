/// Server's answer to one upload (docs/06 → sync_ride).
class SyncAck {
  const SyncAck({this.acked = const {}, this.rejected = const {}});

  /// Point ids the server stored now or already had.
  final Set<String> acked;

  /// Point ids the server will never store (out of range, far future).
  /// They are dropped from the queue like acked ones.
  final Set<String> rejected;

  Set<String> get done => {...acked, ...rejected};
}

/// Uploads one ride row plus a batch of its points. Must be idempotent:
/// the same call may be repeated after a lost response.
abstract interface class RideSyncApi {
  Future<SyncAck> upload(
    Map<String, Object?> ride,
    List<Map<String, Object?>> points,
  );
}

/// The server answered without accounting for every point sent; retrying
/// immediately would loop, so the worker backs off instead.
class SyncProtocolException implements Exception {
  const SyncProtocolException(this.missing);
  final int missing;
  @override
  String toString() => 'Server did not acknowledge $missing points';
}

/// Result of one worker pass.
class SyncRun {
  const SyncRun({this.requests = 0, this.points = 0});
  final int requests;
  final int points;
}
