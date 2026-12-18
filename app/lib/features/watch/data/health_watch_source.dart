import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:logging/logging.dart';

import '../domain/watch_heart_rate.dart';

final _log = Logger('watch');

/// Watch heart rate from the phone's health store (ADR-016): Health Connect on
/// Android, Apple Health on iOS. Garmin Connect, Samsung Health, Fitbit and
/// others write there; REPSI only reads heart rate, on demand.
class HealthWatchSource {
  HealthWatchSource({Health? health, this.platform, this.web = kIsWeb})
    : _health = health ?? Health();

  final Health _health;

  /// Overrides [defaultTargetPlatform] in tests.
  final TargetPlatform? platform;
  final bool web;

  static const _types = [HealthDataType.HEART_RATE];
  static const _read = [HealthDataAccess.READ];

  Future<void>? _configured;

  /// iOS never says whether read access was granted; remember that we asked.
  bool _askedOnIos = false;

  TargetPlatform get _platform => platform ?? defaultTargetPlatform;
  bool get _android => _platform == TargetPlatform.android;
  bool get _supported => !web && (_android || _platform == TargetPlatform.iOS);

  Future<void> _ready() => _configured ??= _health.configure();

  Future<WatchLink> status() async {
    if (!_supported) return WatchLink.unsupported;
    try {
      await _ready();
      if (_android &&
          await _health.getHealthConnectSdkStatus() !=
              HealthConnectSdkStatus.sdkAvailable) {
        return WatchLink.needsHealthConnect;
      }
      final granted = await _health.hasPermissions(_types, permissions: _read);
      if (granted == true || (granted == null && _askedOnIos)) {
        return WatchLink.connected;
      }
      return WatchLink.notConnected;
    } catch (e) {
      _log.fine('health store unavailable: $e');
      return WatchLink.unsupported;
    }
  }

  /// Installs Health Connect (Android 13 and lower open the Play Store) or
  /// shows the system permission screen for heart-rate reads.
  Future<WatchLink> connect() async {
    final now = await status();
    try {
      switch (now) {
        case WatchLink.needsHealthConnect:
          await _health.installHealthConnect();
        case WatchLink.notConnected:
          await _health.requestAuthorization(_types, permissions: _read);
          if (!_android) _askedOnIos = true;
        case WatchLink.unsupported || WatchLink.connected:
          return now;
      }
    } catch (e) {
      _log.info('watch data connect failed: $e');
    }
    return status();
  }

  /// Heart-rate readings between [from] and [to]; empty when none or on error.
  Future<List<HeartRateSample>> heartRate(DateTime from, DateTime to) async {
    if (!_supported) return const [];
    try {
      await _ready();
      final points = await _health.getHealthDataFromTypes(
        types: _types,
        startTime: from,
        endTime: to,
      );
      return [
        for (final p in points)
          if (p.value case NumericHealthValue(:final numericValue))
            HeartRateSample(
              at: p.dateFrom.toUtc(),
              bpm: numericValue.toDouble(),
              source: p.sourceName,
            ),
      ];
    } catch (e) {
      _log.info('heart rate read failed: $e');
      return const [];
    }
  }
}
