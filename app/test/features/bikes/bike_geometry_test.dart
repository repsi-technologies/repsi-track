import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/bikes/domain/bike.dart';
import 'package:repsi_track/features/bikes/presentation/bike_geometry.dart';

void main() {
  test('every drawing has the proportions of a real bike', () {
    for (final k in BikeKind.values) {
      final g = BikeGeometry.of(k);
      printOnFailure('$k: wheelbase ${g.wheelbase.round()}');
      final (least, most) = switch (k) {
        BikeKind.kids => (640, 760),
        BikeKind.folding => (900, 1050),
        BikeKind.mtb => (1130, 1230),
        BikeKind.ebike => (1080, 1180),
        _ => (950, 1100),
      };
      expect(g.wheelbase, inInclusiveRange(least, most));
      // Both wheels stand on the ground and don't touch each other.
      expect(g.front.dy, closeTo(g.wheelR, 0.001));
      expect(g.rear.dy, closeTo(g.wheelR, 0.001));
      expect(g.wheelbase, greaterThan(g.wheelR * 2));
      // The front tyre clears the frame; the saddle is above the frame.
      expect(g.headLow.dy, greaterThan(g.wheelR * 2 - 30));
      expect(g.saddle, greaterThan(g.seatTube + 60));
    }
  });
}
