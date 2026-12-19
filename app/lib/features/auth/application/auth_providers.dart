import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/di/providers.dart';
import '../data/auth_repository.dart';
import '../data/google_account_sheet.dart';

final authRepositoryProvider = Provider<AuthRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null
      ? null
      : AuthRepository(
          client,
          Env.supabaseUrl,
          Env.supabasePublishableKey,
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? GoogleAccountSheet(Env.googleServerClientId)
              : null,
        );
});

/// Whether there is a session right now. Listens to the auth stream itself:
/// a StreamProvider in between is paused while no widget watches it, which left
/// this at "signed out" after Google sign-in and froze the splash.
final isSignedInProvider = Provider<bool>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  if (repo == null) return false;
  final signedIn = repo.currentSession != null;
  final sub = repo.authChanges().listen((_) {
    if ((repo.currentSession != null) != signedIn) ref.invalidateSelf();
  }, onError: (Object _) {});
  ref.onDispose(sub.cancel);
  return signedIn;
});
