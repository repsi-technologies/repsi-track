/// Whether the app may read the device location, independent of platform.
enum LocationAccess {
  /// Allowed (while in use or always).
  granted,

  /// Not allowed yet; the app may ask.
  denied,

  /// Refused permanently — the rider must change it in system settings or,
  /// on the web, in the browser's site settings.
  blocked,

  /// This platform has no location support (e.g. Linux desktop).
  unsupported,
}
