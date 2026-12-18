import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/auth_providers.dart';
import '../data/auth_repository.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/repsi_logo.dart';

final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

String? validateEmail(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Enter your email';
  if (!emailPattern.hasMatch(s)) return 'That email doesn\'t look right';
  return null;
}

/// Shared layout for login / sign-up / verify: photo, one big line, the form.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.footer,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? footer;
  final bool showBack;

  /// Header photo shown behind the form (phones) or beside it (wide screens).
  static const photo = RidePhotos.sunset;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final form = LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight, maxWidth: 440),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.lg),
                  child: SizedBox(
                    height: 24,
                    child: showBack
                        ? null
                        : const Align(
                            alignment: Alignment.centerLeft,
                            child: RepsiLogo(height: 24),
                          ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Keeps the photo in view; gives way on short screens and
                    // when the keyboard is open.
                    SizedBox(height: (c.maxHeight * 0.26).clamp(32.0, 260.0)),
                    Text(
                      title.toUpperCase(),
                      semanticsLabel: title,
                      style: t.displayLarge,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(subtitle, style: t.bodyMedium),
                    const SizedBox(height: AppSpacing.xxl),
                    ...children,
                    if (footer != null) ...[
                      const SizedBox(height: AppSpacing.xxl),
                      footer!,
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.ink,
      extendBodyBehindAppBar: true,
      appBar: showBack
          ? AppBar(backgroundColor: Colors.transparent, elevation: 0)
          : null,
      body: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 900) {
            // Desktop / tablet landscape: photo panel beside the form.
            return Row(
              children: [
                const Expanded(
                  child: PhotoBackdrop(
                    asset: photo,
                    fadeEnd: Alignment.centerRight,
                  ),
                ),
                SizedBox(width: 520, child: SafeArea(child: form)),
              ],
            );
          }
          return Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: (c.maxHeight * 0.55).clamp(240.0, 520.0),
                child: const PhotoBackdrop(asset: photo, fadeStart: 0.3),
              ),
              SafeArea(child: form),
            ],
          );
        },
      ),
    );
  }
}

class AuthErrorText extends StatelessWidget {
  const AuthErrorText(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 200),
    child: message == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: AppColors.danger,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    message!,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.danger),
                  ),
                ),
              ],
            ),
          ),
  );
}

/// "or" divider + Google button.
class SocialSignIn extends ConsumerStatefulWidget {
  const SocialSignIn({super.key});

  @override
  ConsumerState<SocialSignIn> createState() => _SocialSignInState();
}

class _SocialSignInState extends ConsumerState<SocialSignIn> {
  bool _busy = false;

  void _say(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _google() async {
    final repo = ref.read(authRepositoryProvider);
    if (repo == null) return;
    if (!AuthRepository.googleSupportedOnThisPlatform) {
      _say('On desktop, sign in with your email code.');
      return;
    }
    setState(() => _busy = true);
    try {
      if (!await repo.isGoogleEnabled()) {
        _say('Google sign-in is coming soon. Use your email code for now.');
        return;
      }
      await repo.signInWithGoogle();
    } catch (e) {
      _say(describeAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text('or', style: Theme.of(context).textTheme.labelMedium),
          ),
          const Expanded(child: Divider()),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      OutlinedButton.icon(
        onPressed: _busy ? null : _google,
        icon: _busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text(
                'G',
                style: TextStyle(
                  fontFamily: AppTypography.family,
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
        label: const Text('Continue with Google'),
      ),
    ],
  );
}
