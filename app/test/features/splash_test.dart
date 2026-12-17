import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:repsi_track/core/routing/router.dart';
import 'package:repsi_track/features/auth/application/auth_providers.dart';
import 'package:repsi_track/features/auth/presentation/splash_screen.dart';
import 'package:repsi_track/features/profile/application/profile_providers.dart';
import 'package:repsi_track/features/profile/domain/profile.dart';

/// Profile fetch that never finishes — what a flaky network looks like when
/// the request keeps being retried.
class _HangingProfile extends MyProfileNotifier {
  @override
  Future<Profile?> build() => Completer<Profile?>().future;
}

class _NoProfileYet extends MyProfileNotifier {
  @override
  Future<Profile?> build() async => null;
}

Future<void> _pumpSplash(WidgetTester t, MyProfileNotifier Function() p) {
  final router = GoRouter(
    initialLocation: Routes.splash,
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.home, builder: (_, _) => const Text('HOME')),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, _) => const Text('ONBOARD'),
      ),
      GoRoute(path: Routes.login, builder: (_, _) => const Text('LOGIN')),
    ],
  );
  return t.pumpWidget(
    ProviderScope(
      overrides: [
        isSignedInProvider.overrideWithValue(true),
        myProfileProvider.overrideWith(p),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
}

void main() {
  testWidgets('a profile that never loads does not trap the rider', (t) async {
    await _pumpSplash(t, _HangingProfile.new);
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.text('HOME'), findsNothing);
    await t.pump(SplashScreen.profileTimeout);
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('a new rider without a profile goes to onboarding', (t) async {
    await _pumpSplash(t, _NoProfileYet.new);
    await t.pump(const Duration(milliseconds: 1500));
    await t.pumpAndSettle();
    expect(find.text('ONBOARD'), findsOneWidget);
  });
}
