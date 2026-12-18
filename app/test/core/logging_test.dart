import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:repsi_track/core/logging/logger.dart';

LogRecord rec(String logger, Level level) =>
    LogRecord(level, 'Saving session: Session(accessToken: secret…)', logger);

void main() {
  test('supabase debug records (sessions, tokens) are never printed', () {
    expect(shouldPrint(rec('supabase.auth', Level.FINEST)), isFalse);
    expect(shouldPrint(rec('supabase.auth', Level.FINE)), isFalse);
    expect(shouldPrint(rec('supabase.supabase_flutter', Level.FINER)), isFalse);
  });

  test('supabase warnings and app debug records still print', () {
    expect(shouldPrint(rec('supabase.auth', Level.INFO)), isTrue);
    expect(shouldPrint(rec('supabase.auth', Level.WARNING)), isTrue);
    expect(shouldPrint(rec('sync', Level.FINE)), isTrue);
    expect(shouldPrint(rec('tracking', Level.FINEST)), isTrue);
  });
}
