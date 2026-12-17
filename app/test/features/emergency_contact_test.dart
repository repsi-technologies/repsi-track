import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/safety/domain/emergency_contact.dart';

void main() {
  group('toE164', () {
    test('Indian 10-digit numbers get +91', () {
      expect(toE164('98765 43210'), '+919876543210');
      expect(toE164('098765-43210'), '+919876543210');
    });
    test('international numbers are kept', () {
      expect(toE164('+44 7700 900123'), '+447700900123');
      expect(toE164('0044 7700 900123'), '+447700900123');
    });
    test('garbage is rejected', () {
      expect(toE164('12'), isNull);
      expect(toE164('abc'), isNull);
      expect(toE164(''), isNull);
    });
  });
}
