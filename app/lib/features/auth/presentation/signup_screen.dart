import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../application/auth_providers.dart';
import '../data/auth_repository.dart';
import 'auth_widgets.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  bool _agreed = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_agreed) {
      setState(
        () =>
            _error = 'Please accept the terms and privacy policy to continue.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)!
          .sendCode(
            email: _email.text,
            createUser: true,
            displayName: _name.text,
          );
      if (!mounted) return;
      final q =
          'email=${Uri.encodeComponent(_email.text.trim())}&mode=signup&name=${Uri.encodeComponent(_name.text.trim())}';
      context.push('${Routes.verify}?$q');
    } catch (e) {
      setState(() => _error = describeAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AuthScaffold(
      title: 'Join REPSI TRACK',
      subtitle: 'Track rides, share your live location and find riders heading your way.',
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Already riding with us?', style: t.bodyMedium),
          TextButton(
            onPressed: () => context.go(Routes.login),
            child: const Text('Sign in'),
          ),
        ],
      ),
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                validator: (v) {
                  final s = v?.trim() ?? '';
                  if (s.length < 2) return 'Enter at least 2 characters';
                  if (s.length > 40) return 'Keep it under 40 characters';
                  return null;
                },
                decoration: const InputDecoration(
                  labelText: 'Name riders will see',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.done,
                validator: validateEmail,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          onTap: () => setState(() => _agreed = !_agreed),
          child: Row(
            children: [
              Checkbox(
                value: _agreed,
                onChanged: (v) => setState(() => _agreed = v ?? false),
              ),
              Expanded(
                child: Text(
                  'I agree to the Terms and Privacy Policy, including how my location is used.',
                  style: t.bodySmall,
                ),
              ),
            ],
          ),
        ),
        AuthErrorText(_error),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: 'Create account',
          icon: Icons.arrow_forward_rounded,
          loading: _busy,
          onPressed: _submit,
        ),
        const SizedBox(height: AppSpacing.xxl),
        const SocialSignIn(),
      ],
    );
  }
}
