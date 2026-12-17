import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/utils/geo.dart';

void main() {
  group('haversineM', () {
    test('zero for identical points', () {
      expect(haversineM(12.97, 77.59, 12.97, 77.59), 0);
    });

    test('one degree of latitude is ~111.2 km', () {
      expect(haversineM(0, 0, 1, 0), closeTo(111195, 50));
    });

    test('short city segment (~100 m east at Bengaluru latitude)', () {
      // 0.000922° lng at 12.97°N ≈ 100 m
      expect(haversineM(12.97, 77.59, 12.97, 77.590922), closeTo(100, 1));
    });
  });

  group('bearingDeg', () {
    test('north, east, south, west', () {
      expect(bearingDeg(0, 0, 1, 0), closeTo(0, 1e-9));
      expect(bearingDeg(0, 0, 0, 1), closeTo(90, 1e-9));
      expect(bearingDeg(1, 0, 0, 0), closeTo(180, 1e-9));
      expect(bearingDeg(0, 1, 0, 0), closeTo(270, 1e-9));
    });
  });

  group('headingDiffDeg', () {
    test('wraps around north', () {
      expect(headingDiffDeg(350, 10), 20);
      expect(headingDiffDeg(10, 350), 20);
    });

    test('opposite directions are 180', () {
      expect(headingDiffDeg(90, 270), 180);
    });

    test('handles values outside 0..360', () {
      expect(headingDiffDeg(-10, 370), 20);
    });
  });
}
