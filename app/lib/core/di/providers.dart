import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../db/app_database.dart';

/// Tries a failed load twice more, then lets the screen say so. Riverpod's own
/// ten tries show a spinner for minutes when there is no internet. Supabase has
/// already tried for 10 s when it can't renew an expired session.
Duration? retryLoad(int retryCount, Object error) =>
    retryCount >= 2 || error is AuthRetryableFetchException
    ? null
    : ProviderContainer.defaultRetry(retryCount, error);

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

/// Signed-in user's id; null when signed out or without a backend. Local
/// rides, pending counts and uploads are scoped to it.
final currentUserIdProvider = Provider<String?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  final sub = client.auth.onAuthStateChange.listen(
    (_) => ref.invalidateSelf(),
    onError: (Object _) {}, // offline token refresh; auth_repository logs it
  );
  ref.onDispose(sub.cancel);
  return client.auth.currentUser?.id;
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
      : ref
            .watch(appDatabaseProvider)
            .watchPendingPointCount(ref.watch(currentUserIdProvider)),
);
