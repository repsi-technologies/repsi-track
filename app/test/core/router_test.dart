import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:repsi_track/core/routing/router.dart';

void main() {
  testWidgets('an OAuth return link lands on the splash, not an error page', (
    t,
  ) async {
    final router = GoRouter(
      initialLocation: 'app.repsi.track://login-callback?code=abc',
      onException: goToSplashOnUnknownRoute,
      routes: [
        GoRoute(path: Routes.splash, builder: (_, _) => const Text('SPLASH')),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(MaterialApp.router(routerConfig: router));
    await t.pumpAndSettle();
    expect(find.text('SPLASH'), findsOneWidget);
    expect(find.textContaining('Page Not Found'), findsNothing);

    router.go('/'); // "Go to home page" on the old error screen
    await t.pumpAndSettle();
    expect(find.text('SPLASH'), findsOneWidget);
  });
}
