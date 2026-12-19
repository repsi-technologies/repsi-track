import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/di/providers.dart';
import 'core/logging/logger.dart';

/// Bootstrap only. Feature logic lives under lib/features.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureLogging();

  if (Env.isBackendConfigured) {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabasePublishableKey,
      // Providers try again themselves (retryLoad).
      postgrestOptions: const PostgrestClientOptions(retryEnabled: false),
    );
  } else {
    appLogger('bootstrap')
        .warning('Supabase not configured; backend features disabled');
  }

  runApp(const ProviderScope(retry: retryLoad, child: RepsiApp()));
}
