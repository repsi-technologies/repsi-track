import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

/// Call once at startup. Debug builds print everything; release builds keep
/// warnings and above (Crashlytics hook is added in a later stage).
void configureLogging() {
  Logger.root.level = kReleaseMode ? Level.WARNING : Level.ALL;
  Logger.root.onRecord.listen((r) {
    if (!shouldPrint(r)) return;
    final error = r.error == null ? '' : ' | ${r.error}';
    debugPrint(
      '${r.time.toIso8601String()} ${r.level.name} ${r.loggerName}: ${r.message}$error',
    );
    if (r.stackTrace != null && r.level >= Level.SEVERE) {
      debugPrint(r.stackTrace.toString());
    }
  });
}

/// Supabase's FINE/FINEST records contain whole sessions (access, refresh
/// and Google provider tokens, email). They never reach the device log,
/// not even in debug builds — logcat is readable over USB.
@visibleForTesting
bool shouldPrint(LogRecord r) =>
    !(r.loggerName.startsWith('supabase') && r.level < Level.INFO);

Logger appLogger(String name) => Logger(name);
