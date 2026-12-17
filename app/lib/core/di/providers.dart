import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../db/app_database.dart';

/// Local database. Overridden in tests with an in-memory instance.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Supabase client, or null when the app runs without backend config.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  return Env.isBackendConfigured ? Supabase.instance.client : null;
});

/// Injectable clock so time-dependent logic is testable.
final clockProvider = Provider<DateTime Function()>(
  (ref) =>
      () => DateTime.now().toUtc(),
);

/// Sample data for UI previews is shown only in dev builds. Prod shows real
/// data or empty states — never fake rides or riders.
final previewDataProvider = Provider<bool>((ref) => Env.isDev);

/// Points recorded locally but not yet acknowledged by the server.
/// Web is a UI-preview target only (rides are recorded on Android/iOS), so
/// the local database isn't opened there.
final pendingPointCountProvider = StreamProvider<int>(
  (ref) => kIsWeb
      ? Stream.value(0)
      : ref.watch(appDatabaseProvider).watchPendingPointCount(),
);
