import '../domain/location_access.dart';
import '../domain/location_provider.dart';
import '../domain/location_sample.dart';
import 'browser_geolocation.dart';
import 'location_access_service.dart';

/// Location access on the website (ADR-024).
class BrowserLocationAccess extends LocationAccessService {
  BrowserLocationAccess(this._geo);
  final BrowserGeolocation _geo;

  /// Safari goes on answering "prompt" after the rider tapped Allow, so what
  /// happened on this page counts for more than what the browser says.
  LocationAccess? _seen;

  @override
  Future<LocationAccess> check() async {
    if (!_geo.supported) return LocationAccess.unsupported;
    return switch (await _geo.permission()) {
      BrowserPermission.granted => LocationAccess.granted,
      BrowserPermission.denied => LocationAccess.blocked,
      _ => _seen ?? LocationAccess.denied,
    };
  }

  @override
  Future<LocationAccess> request() async {
    if (!_geo.supported) return LocationAccess.unsupported;
    try {
      await currentPosition(const Duration(seconds: 15));
    } on BrowserLocationException {
      // A slow or missing fix comes after the rider said yes.
    }
    return _seen!;
  }

  @override
  Future<LocationSample> currentPosition(Duration timeLimit) async {
    try {
      final fix = await _geo.current(timeLimit);
      _seen = LocationAccess.granted;
      return fix;
    } on BrowserLocationException catch (e) {
      denied(e.error == BrowserLocationError.denied);
      rethrow;
    }
  }

  void denied(bool yes) =>
      _seen = yes ? LocationAccess.blocked : LocationAccess.granted;

  /// Browsers don't tell; the accuracy of the first fix shows it.
  @override
  Future<bool?> precise() async => null;

  /// Browsers don't tell; a missing fix shows in the GPS check instead.
  @override
  Future<bool?> servicesEnabled() async => null;

  @override
  Future<bool> openSettings() async => false;
}

/// GPS through the browser, for riders on the website (ADR-024). It only runs
/// while the page is on screen.
class BrowserLocationProvider implements LocationProvider {
  BrowserLocationProvider(this._geo, this._access);
  final BrowserGeolocation _geo;
  final BrowserLocationAccess _access;

  @override
  LocationSource get source => LocationSource.phone;

  @override
  Future<ProviderReadiness> checkReadiness() async =>
      switch (await _access.check()) {
        LocationAccess.granted => ProviderReadiness.ready,
        LocationAccess.denied => ProviderReadiness.permissionDenied,
        LocationAccess.blocked => ProviderReadiness.permissionDeniedForever,
        LocationAccess.unsupported => ProviderReadiness.deviceUnavailable,
      };

  /// Browsers report a tunnel or a slow fix as an error and carry on by
  /// themselves. Only a refused permission ends the recording.
  @override
  Stream<LocationSample> start(TrackingProfile profile) =>
      _geo.watch().handleError(
        (Object _) {},
        test: (e) {
          if (e is! BrowserLocationException) return false;
          if (e.error != BrowserLocationError.denied) return true;
          _access.denied(true);
          return false;
        },
      );

  @override
  Future<void> stop() async {}
}
