import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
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
    duration: const Duration(milliseconds: 1100),
  )..forward();

  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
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
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    final slide = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
    );
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: Stack(
        children: [
          // Warm glow behind the mark, echoing the REPSI banner background.
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.2),
                  radius: 0.9,
                  colors: [Color(0xFF3A2417), Color(0xFF1C1410), AppColors.ink],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
          ),
          Center(
            child: FadeTransition(
              opacity: fade,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ScaleTransition(
                    scale: Tween(begin: 0.85, end: 1.0).animate(fade),
                    child: const RepsiMark(size: 84),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  const RepsiLogo(height: 40),
                  const SizedBox(height: AppSpacing.sm),
                  SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.6),
                      end: Offset.zero,
                    ).animate(slide),
                    child: Text(
                      'TRACK',
                      style: AppTypography.overline.copyWith(
                        fontSize: 14,
                        letterSpacing: 8,
                        color: AppColors.flameBright,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: FadeTransition(
              opacity: slide,
              child: Text(
                'RIDE TOGETHER. TRACK SMARTER.',
                textAlign: TextAlign.center,
                style: AppTypography.overline.copyWith(
                  letterSpacing: 2.4,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
