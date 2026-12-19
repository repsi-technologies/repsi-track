import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/widgets/repsi_logo.dart';
import '../../profile/application/profile_providers.dart';
import '../application/auth_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  /// Longest the splash waits for the profile before opening Home.
  static const profileTimeout = Duration(seconds: 8);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..forward();

  Timer? _next;

  @override
  void initState() {
    super.initState();
    _next = Timer(const Duration(milliseconds: 1400), _route);
  }

  /// Opens the next screen. If the router sends the rider straight back here
  /// (the session changed in between), it decides again a second later, so
  /// the splash can never be the last stop.
  Future<void> _route() async {
    await _openNext();
    if (mounted) _next = Timer(const Duration(seconds: 1), _route);
  }

  Future<void> _openNext() async {
    if (!ref.read(isSignedInProvider)) {
      context.go(Routes.login);
      return;
    }
    try {
      // Bounded: a flaky network makes the profile fetch retry indefinitely,
      // and nobody should be stuck on the splash.
      final profile = await ref
          .read(myProfileProvider.future)
          .timeout(SplashScreen.profileTimeout);
      if (!mounted) return;
      context.go(
        profile?.isOnboarded == true ? Routes.home : Routes.onboarding,
      );
    } catch (_) {
      // Offline or slow at launch: let the rider in; recording never needs
      // network, and the profile keeps loading in the background.
      if (mounted) context.go(Routes.home);
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: fade,
          child: const RepsiLogo(height: 44),
        ),
      ),
    );
  }
}
