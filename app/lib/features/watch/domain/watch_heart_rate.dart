import 'dart:math' as math;

/// How the phone's health store is linked to REPSI TRACK (ADR-016).
enum WatchLink {
  /// Web, desktop, or the health store isn't reachable.
  unsupported,

  /// Android: Health Connect is missing or needs an update.
  needsHealthConnect,

  /// Health store present; the rider hasn't allowed heart-rate reads.
  notConnected,

  /// Heart-rate reads allowed.
  connected,
}

/// One heart-rate reading that a watch app (Garmin Connect, …) wrote to the
/// phone's health store.
class HeartRateSample {
  const HeartRateSample({
    required this.at,
    required this.bpm,
    required this.source,
  });

  final DateTime at;
  final double bpm;

  /// App that wrote it, e.g. "Garmin Connect".
  final String source;
}

/// Heart rate over one ride, from the rider's watch. Read on demand, never
/// stored or uploaded (ADR-016).
class WatchHeartRate {
  const WatchHeartRate({
    required this.avgBpm,
    required this.maxBpm,
    required this.samples,
    required this.sources,
  });

  final int avgBpm;
  final int maxBpm;
  final int samples;
  final List<String> sources;

  /// Fewer readings than this inside a ride is noise, not a ride's heart rate.
  static const minSamples = 3;

  /// Readings outside a human range are sensor glitches.
  static const lowestBpm = 30.0;
  static const highestBpm = 230.0;

  /// Summary of the readings taken between [from] and [to], or null when there
  /// aren't enough plausible ones.
  static WatchHeartRate? summarize(
    Iterable<HeartRateSample> readings,
    DateTime from,
    DateTime to,
  ) {
    final inRide = [
      for (final r in readings)
        if (!r.at.isBefore(from) &&
            !r.at.isAfter(to) &&
            r.bpm >= lowestBpm &&
            r.bpm <= highestBpm)
          r,
    ];
    if (inRide.length < minSamples) return null;
    final sum = inRide.fold<double>(0, (a, r) => a + r.bpm);
    final top = inRide.map((r) => r.bpm).reduce(math.max);
    final sources = {for (final r in inRide) r.source}.toList()..sort();
    return WatchHeartRate(
      avgBpm: (sum / inRide.length).round(),
      maxBpm: top.round(),
      samples: inRide.length,
      sources: sources,
    );
  }
}
