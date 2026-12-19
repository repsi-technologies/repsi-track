import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/routing/router.dart';
import 'package:repsi_track/features/auth/application/auth_providers.dart';
import 'package:repsi_track/features/auth/data/auth_repository.dart';
import 'package:repsi_track/features/auth/presentation/splash_screen.dart';
import 'package:repsi_track/features/profile/application/profile_providers.dart';
import 'package:repsi_track/features/profile/domain/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Signed out until [signIn], like the app while the rider is in Google's
/// browser page.
class _FakeAuth implements AuthRepository {
  final _changes = StreamController<AuthState>.broadcast();
  Session? _session;

  void signIn() {
    _session = Session(
      accessToken: 'a',
      tokenType: 'bearer',
      user: const User(
        id: 'u1',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-12-18T00:00:00Z',
      ),
    );
    _changes.add(AuthState(AuthChangeEvent.signedIn, _session));
  }

  @override
  Session? get currentSession => _session;

  @override
  Stream<AuthState> authChanges() => _changes.stream;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _NewRider extends MyProfileNotifier {
  @override
  Future<Profile?> build() async => null;
}

void main() {
  testWidgets('coming back from Google leaves the splash', (t) async {
    final auth = _FakeAuth();
    final c = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        myProfileProvider.overrideWith(_NewRider.new),
      ],
    );
    final router = c.read(routerProvider);
    String path() => router.routerDelegate.currentConfiguration.uri.path;
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 1));
    expect(path(), Routes.login);

    auth.signIn();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(SplashScreen), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    await t.pump(const Duration(seconds: 1));
    expect(path(), Routes.onboarding);

    await t.pumpWidget(const SizedBox());
    c.dispose();
  });
}
