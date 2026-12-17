import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

/// Call once at startup. Debug builds print everything; release builds keep
/// warnings and above (Crashlytics hook is added in a later stage).
void configureLogging() {
  Logger.root.level = kReleaseMode ? Level.WARNING : Level.ALL;
  Logger.root.onRecord.listen((r) {
    final error = r.error == null ? '' : ' | ${r.error}';
    debugPrint(
      '${r.time.toIso8601String()} ${r.level.name} ${r.loggerName}: ${r.message}$error',
    );
    if (r.stackTrace != null && r.level >= Level.SEVERE) {
      debugPrint(r.stackTrace.toString());
    }
  });
}

Logger appLogger(String name) => Logger(name);
