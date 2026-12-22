import 'browser_geolocation.dart';

/// Only the web build has a browser.
BrowserGeolocation browserGeolocation() =>
    throw UnsupportedError('No browser on this platform');
