import '../domain/location_sample.dart';

export 'browser_geolocation_stub.dart'
    if (dart.library.js_interop) 'browser_geolocation_web.dart';

/// What the browser says about location for this site.
enum BrowserPermission { granted, prompt, denied, unknown }

enum BrowserLocationError { denied, unavailable, timeout }

class BrowserLocationException implements Exception {
  const BrowserLocationException(this.error);
  final BrowserLocationError error;

  @override
  String toString() => switch (error) {
    BrowserLocationError.denied => 'Location permission denied',
    BrowserLocationError.unavailable => 'Position unavailable',
    BrowserLocationError.timeout => 'Position timed out',
  };
}

/// The browser's own location API, behind an interface so that its rules can
/// be tested without a browser.
abstract interface class BrowserGeolocation {
  /// False in browsers without the API and on pages without https.
  bool get supported;

  Future<BrowserPermission> permission();

  /// One fix. Asks for permission if the browser hasn't yet; the time limit
  /// starts after the answer. Throws [BrowserLocationException].
  Future<LocationSample> current(Duration timeLimit);

  /// Fixes until cancelled, with [BrowserLocationException]s in between.
  Stream<LocationSample> watch();
}
