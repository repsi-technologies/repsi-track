import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../domain/location_access.dart';

/// The Android 13+ notification permission. Recording never depends on it,
/// but without it the "Ride in progress" notification is hidden from the
/// shade and lock screen. Other platforms report [LocationAccess.unsupported]:
/// iOS shows the blue location pill instead, and web/desktop don't record.
class NotificationAccessService {
  const NotificationAccessService({this.platform, this.web = kIsWeb});

  /// Overrides for tests; defaults to the running platform.
  final TargetPlatform? platform;
  final bool web;

  bool get _android =>
      !web && (platform ?? defaultTargetPlatform) == TargetPlatform.android;

  Future<LocationAccess> check() =>
      _guard(() => Permission.notification.status);

  /// Shows the system prompt when Android still allows it.
  Future<LocationAccess> request() =>
      _guard(() => Permission.notification.request());

  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  Future<LocationAccess> _guard(
    Future<PermissionStatus> Function() call,
  ) async {
    if (!_android) return LocationAccess.unsupported;
    try {
      final s = await call();
      return s.isGranted || s.isLimited || s.isProvisional
          ? LocationAccess.granted
          : s.isPermanentlyDenied || s.isRestricted
          ? LocationAccess.blocked
          : LocationAccess.denied;
    } catch (_) {
      // No plugin (tests) or an OEM quirk: never block a ride on this.
      return LocationAccess.unsupported;
    }
  }
}
