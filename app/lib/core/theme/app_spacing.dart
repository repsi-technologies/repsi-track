/// 4 px grid and corner radii. Controls are crisp (4 px); photos and the map
/// run edge to edge with no radius at all.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Space between two sections of a page.
  static const double section = 44;

  /// Horizontal page gutter.
  static const double page = 20;

  static const double radius = 4;
  static const double radiusSheet = 16;

  static const double buttonHeight = 56;
  static const double minTouchTarget = 48;

  /// Ride-screen controls: usable with gloves, one hand, on a moving bike.
  static const double rideControl = 72;
}
