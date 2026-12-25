import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/features/safety/domain/crash_detector.dart';
import 'package:repsi_track/features/safety/domain/sos_message.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 25, 9);
  DateTime t(double s) => t0.add(Duration(milliseconds: (s * 1000).round()));

  group('SOS message', () {
    test('name, place, time and live link, in plain SMS letters', () {
      final m = sosText(
        name: 'Asha',
        at: const GeoPoint(12.9763123, 77.5929456),
        accuracyM: 6,
        when: t0,
        liveUrl: 'https://track.repsi.app/live/#abc',
      );
      expect(m, startsWith('SOS. This is Asha. I need help. I am here ('));
      expect(m, contains('https://maps.google.com/?q=12.97631,77.59295'));
      expect(m, endsWith('Follow me live: https://track.repsi.app/live/#abc'));
      expect(m, isNot(contains('rough')));
      expect(m.codeUnits.every((c) => c < 128), isTrue);
    });
    test('says so when the place is rough or missing', () {
      expect(
        sosText(at: const GeoPoint(12, 77), accuracyM: 900),
        contains('Only a rough place, within 900 m.'),
      );
      expect(
        sosText(),
        'SOS. I need help. My phone has no location right now.',
      );
    });
    test('SMS links for both phones carry everyone and the whole text', () {
      const body = 'Help & come: https://x.y/?q=1,2#z';
      final android = smsUri(['+911', '+912'], body, ios: false);
      expect(android.toString(), startsWith('sms:+911,+912?body=Help%20%26'));
      expect(android.queryParameters['body'], body);
      final ios = smsUri(['+911', '+912'], body, ios: true);
      expect(ios.toString(), startsWith('sms:/open?addresses=+911,+912&body='));
      expect(ios.toString(), endsWith(Uri.encodeComponent(body)));
    });
  });

  group('crash check', () {
    late CrashDetector d;
    setUp(() => d = CrashDetector());

    test('a hard knock at speed, then lying still', () {
      d
        ..speed(8, t(0))
        ..acceleration(85, t(1));
      expect(d.check(t(20), lastMoveAt: t(3)), isFalse);
      expect(d.check(t(32), lastMoveAt: t(3)), isTrue);
      expect(d.check(t(40), lastMoveAt: t(3)), isFalse, reason: 'told once');
    });
    test('a pothole: the rider rides on', () {
      d
        ..speed(8, t(0))
        ..acceleration(85, t(1));
      expect(d.check(t(15), lastMoveAt: t(14)), isFalse);
      expect(d.check(t(60), lastMoveAt: t(14)), isFalse);
    });
    test('the phone dropped while standing or walking', () {
      d.acceleration(150, t(0));
      d.speed(1.4, t(5));
      d.acceleration(150, t(6));
      expect(d.check(t(60)), isFalse);
      // Long after the last riding speed.
      d.speed(8, t(100));
      d.acceleration(150, t(120));
      expect(d.check(t(200)), isFalse);
    });
    test('rough roads stay below the limit', () {
      d
        ..speed(8, t(0))
        ..acceleration(45, t(1));
      expect(d.check(t(60), lastMoveAt: t(1)), isFalse);
    });
  });
}
