import 'geo_point.dart';

/// A ridden route ready to draw: unbroken stretches, and the jumps between
/// them where nothing was recorded (GPS lost, or paused and moved). Maps draw
/// a stretch as a solid line and a jump as a faint dashed one, so the line
/// never claims a road that wasn't recorded.
class RouteLine {
  const RouteLine(this.parts);

  /// One unbroken stretch.
  factory RouteLine.through(List<GeoPoint> points) =>
      points.isEmpty ? empty : RouteLine([points]);

  static const empty = RouteLine([]);

  /// Each with at least one point.
  final List<List<GeoPoint>> parts;

  bool get isEmpty => parts.isEmpty;
  GeoPoint? get start => isEmpty ? null : parts.first.first;
  GeoPoint? get end => isEmpty ? null : parts.last.last;

  List<GeoPoint> get points => [for (final p in parts) ...p];

  /// From the end of each stretch to the start of the next.
  List<(GeoPoint, GeoPoint)> get jumps => [
    for (var i = 1; i < parts.length; i++) (parts[i - 1].last, parts[i].first),
  ];
}
