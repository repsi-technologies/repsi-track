import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../profile/application/profile_providers.dart';
import '../application/auth_providers.dart';
import '../data/auth_repository.dart';
import 'auth_widgets.dart';

class VerifyCodeScreen extends ConsumerStatefulWidget {
  const VerifyCodeScreen({
    super.key,
    required this.email,
    required this.isSignUp,
    this.displayName,
  });
  final String email;
  final bool isSignUp;
  final String? displayName;

  @override
  ConsumerState<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends ConsumerState<VerifyCodeScreen> {
  static const _length = 6;
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;
  int _cooldown = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
    _code.addListener(() {
      setState(() {});
      if (_code.text.length == _length && !_busy) _verify();
    });
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_cooldown <= 1) t.cancel();
      if (mounted) setState(() => _cooldown--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_code.text.length != _length) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)!
          .verifyCode(email: widget.email, code: _code.text);
      ref.invalidate(myProfileProvider);
      final profile = await ref.read(myProfileProvider.future);
      if (!mounted) return;
      context.go(
        profile?.isOnboarded == true ? Routes.home : Routes.onboarding,
      );
    } catch (e) {
      setState(() {
        _error = describeAuthError(e);
        _code.clear();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref
          .read(authRepositoryProvider)!
          .sendCode(
            email: widget.email,
            createUser: widget.isSignUp,
            displayName: widget.displayName,
          );
      _startCooldown();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('New code sent')));
      }
    } catch (e) {
      setState(() => _error = describeAuthError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AuthScaffold(
      showBack: true,
      title: 'Check your email',
      subtitle: 'Enter the 6-digit code we sent to ${widget.email}.',
      children: [
        GestureDetector(
          onTap: _focus.requestFocus,
          child: Stack(
            children: [
              // Real input, visually hidden; boxes below mirror it.
              Opacity(
                opacity: 0,
                child: TextField(
                  controller: _code,
                  focusNode: _focus,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: _length,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(counterText: ''),
                ),
              ),
              Semantics(
                label:
                    'Verification code, ${_code.text.length} of $_length digits entered',
                child: Row(
                  children: [
                    for (var i = 0; i < _length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _CodeBox(
                          char: i < _code.text.length ? _code.text[i] : '',
                          active: i == _code.text.length,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        AuthErrorText(_error),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: 'Verify',
          loading: _busy,
          onPressed: _code.text.length == _length ? _verify : null,
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: _cooldown > 0
              ? Text('Resend code in ${_cooldown}s', style: t.labelMedium)
              : TextButton(
                  onPressed: _resend,
                  child: const Text('Resend code'),
                ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Can\'t find it? Check spam, or make sure the email is right.',
          textAlign: TextAlign.center,
          style: t.bodySmall,
        ),
      ],
    );
  }
}

class _CodeBox extends StatelessWidget {
  const _CodeBox({required this.char, required this.active});
  final String char;
  final bool active;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 160),
    height: 60,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
      border: Border.all(
        color: active ? AppColors.flame : AppColors.border,
        width: active ? 1.6 : 1,
      ),
    ),
    child: Text(char, style: AppTypography.metricM),
  );
}
