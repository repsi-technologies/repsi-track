import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:geolocator/geolocator.dart';

import '../domain/location_provider.dart';
import '../domain/location_sample.dart';

/// Phone GPS via geolocator (ADR-003 option 1).
///
/// Android: the stream runs inside geolocator's foreground service (type
/// `location`) with an ongoing notification, so recording continues with the
/// screen off. The service starts when the stream is listened to and stops
/// when it is cancelled — so it must only be (re)started while the app is in
/// the foreground (Android 12+). iOS: background location updates with the
/// blue indicator, never auto-paused.
class GeolocatorLocationProvider implements LocationProvider {
  const GeolocatorLocationProvider();

  @override
  LocationSource get source => LocationSource.phone;

  @override
  Future<ProviderReadiness> checkReadiness() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return ProviderReadiness.servicesDisabled;
      }
      return switch (await Geolocator.checkPermission()) {
        LocationPermission.always ||
        LocationPermission.whileInUse => ProviderReadiness.ready,
        LocationPermission.deniedForever =>
          ProviderReadiness.permissionDeniedForever,
        _ => ProviderReadiness.permissionDenied,
      };
    } on MissingPluginException {
      return ProviderReadiness.deviceUnavailable;
    } on UnimplementedError {
      return ProviderReadiness.deviceUnavailable;
    }
  }

  @override
  Stream<LocationSample> start(TrackingProfile profile) =>
      Geolocator.getPositionStream(locationSettings: settingsFor(profile))
          .map(sampleFrom);

  /// Cancelling the stream subscription stops updates and the Android
  /// foreground service; nothing else to release.
  @override
  Future<void> stop() async {}

  @visibleForTesting
  static LocationSettings settingsFor(
    TrackingProfile p, {
    TargetPlatform? platform,
    bool web = kIsWeb,
  }) {
    final os = platform ?? defaultTargetPlatform;
    if (!web && os == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: p.distanceFilterM,
        intervalDuration: p.interval,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Ride in progress',
          notificationText: 'REPSI TRACK is recording your route. Tap to open.',
          notificationChannelName: 'Ride tracking',
          notificationIcon: AndroidResource(
            name: 'ic_stat_ride',
            defType: 'drawable',
          ),
          setOngoing: true,
          // Fixes must be stored even when the phone dozes, e.g. next to the
          // rider at night during a ride of several days.
          enableWakeLock: true,
          color: Color(0xFFF15A24),
        ),
      );
    }
    if (!web && (os == TargetPlatform.iOS || os == TargetPlatform.macOS)) {
      return AppleSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: p.distanceFilterM,
        activityType: ActivityType.fitness,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: p.distanceFilterM,
    );
  }

  @visibleForTesting
  static LocationSample sampleFrom(Position p) => LocationSample(
    lat: p.latitude,
    lng: p.longitude,
    accuracyM: p.accuracy,
    timestampUtc: p.timestamp.toUtc(),
    source: LocationSource.phone,
    // Platforms report 0 / -1 for "unknown"; store null instead.
    altitudeM: p.hasAltitude ? p.altitude : null,
    speedMps: p.hasSpeed && p.speed >= 0 ? p.speed : null,
    headingDeg: p.hasHeading && p.heading >= 0 ? p.heading : null,
    isMocked: p.isMocked,
  );
}
