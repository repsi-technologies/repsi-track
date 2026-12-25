import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/location_access.dart';
import '../domain/location_sample.dart';
import 'geolocator_location_provider.dart';

/// Location permission and service checks through geolocator, which works on
/// Android, iOS, macOS and Windows. (permission_handler has no desktop location
/// support.) The website has its own: `BrowserLocationAccess`.
class LocationAccessService {
  const LocationAccessService();

  Future<LocationAccess> check() => _guard(Geolocator.checkPermission);

  /// Shows the OS / browser prompt when allowed to.
  Future<LocationAccess> request() => _guard(Geolocator.requestPermission);

  /// One fix, for the checks before a ride. Throws when none comes in time.
  Future<LocationSample> currentPosition(Duration timeLimit) async =>
      GeolocatorLocationProvider.sampleFrom(
        await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: LocationAccuracy.best,
            timeLimit: timeLimit,
          ),
        ),
      );

  /// False when only approximate location is allowed; `null` when the
  /// platform can't tell.
  Future<bool?> precise() async {
    try {
      return switch (await Geolocator.getLocationAccuracy()) {
        LocationAccuracyStatus.precise => true,
        LocationAccuracyStatus.reduced => false,
        LocationAccuracyStatus.unknown => null,
      };
    } catch (_) {
      return null;
    }
  }

  /// `null` when the platform can't tell (treated as "unknown", not "off").
  Future<bool?> servicesEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return null;
    }
  }

  /// Opens the app's system settings. Returns false where that isn't possible
  /// (web, Linux).
  Future<bool> openSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  static Future<LocationAccess> _guard(
    Future<LocationPermission> Function() call,
  ) async {
    try {
      return switch (await call()) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.blocked,
        _ => LocationAccess.denied,
      };
    } catch (e) {
      if (e is MissingPluginException ||
          e is UnimplementedError ||
          e is UnsupportedError) {
        return LocationAccess.unsupported;
      }
      rethrow;
    }
  }
}
