import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/location_access.dart';

/// Location permission and service checks through geolocator, which works on
/// Android, iOS, macOS, Windows and the web. (permission_handler has no web or
/// desktop location support — it crashed the web pre-ride check.)
class LocationAccessService {
  const LocationAccessService();

  Future<LocationAccess> check() => _guard(Geolocator.checkPermission);

  /// Shows the OS / browser prompt when allowed to.
  Future<LocationAccess> request() => _guard(Geolocator.requestPermission);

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
