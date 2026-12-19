import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/tracking/domain/point_filter.dart';
import 'package:repsi_track/features/tracking/domain/track_point.dart';

import 'track_helpers.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 18, 6);
  final last = TrackPoint.fromSample(fixAt(t0));
  const filter = PointFilter();

  test('first good fix is accepted', () {
    expect(filter.check(fixAt(t0), null), isNull);
  });

  test('inaccurate fixes (> 25 m) are rejected', () {
    expect(
      filter.check(fixAt(t0, accuracyM: 30), null),
      RejectReason.lowAccuracy,
    );
    expect(filter.check(fixAt(t0, accuracyM: 25), null), isNull);
  });

  test('old or duplicate timestamps are rejected', () {
    expect(filter.check(fixAt(t0, northM: 5), last), RejectReason.outOfOrder);
    expect(
      filter.check(
        fixAt(t0.subtract(const Duration(seconds: 1)), northM: 5),
        last,
      ),
      RejectReason.outOfOrder,
    );
  });

  test('jumps faster than 90 km/h are rejected', () {
    final t = t0.add(const Duration(seconds: 2));
    expect(filter.check(fixAt(t, northM: 40), last), isNull); // 20 m/s
    expect(filter.check(fixAt(t, northM: 60), last), RejectReason.jump);
  });

  test('after a resume the rider may have moved: no jump check', () {
    final t = t0.add(const Duration(seconds: 2));
    expect(
      filter.check(fixAt(t, northM: 5000), last, checkJump: false),
      isNull,
    );
  });

  test(
    'standing still adds no points; the first one after a resume counts',
    () {
      final t = t0.add(const Duration(seconds: 2));
      expect(filter.check(fixAt(t, northM: 3), last), RejectReason.standing);
      expect(filter.check(fixAt(t, northM: 6), last), isNull);
      expect(filter.check(fixAt(t, northM: 1), last, checkJump: false), isNull);
    },
  );

  test('mock locations only in dev builds', () {
    expect(filter.check(fixAt(t0, mocked: true), null), RejectReason.mocked);
    expect(
      const PointFilter(allowMocked: true).check(fixAt(t0, mocked: true), null),
      isNull,
    );
  });
}
