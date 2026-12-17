import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../application/auth_providers.dart';
import '../data/auth_repository.dart';
import 'auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)!
          .sendCode(email: _email.text, createUser: false);
      if (mounted) {
        context.push(
          '${Routes.verify}?email=${Uri.encodeComponent(_email.text.trim())}&mode=login',
        );
      }
    } catch (e) {
      setState(() => _error = describeAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Welcome back',
      subtitle: 'Sign in with your email. We\'ll send you a 6-digit code — no password needed.',
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('New to REPSI?', style: Theme.of(context).textTheme.bodyMedium),
          TextButton(
            onPressed: () => context.go(Routes.signup),
            child: const Text('Create account'),
          ),
        ],
      ),
      children: [
        Form(
          key: _form,
          child: TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.go,
            onFieldSubmitted: (_) => _submit(),
            validator: validateEmail,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
          ),
        ),
        AuthErrorText(_error),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: 'Send code',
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
