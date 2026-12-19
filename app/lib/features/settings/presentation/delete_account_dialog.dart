import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/application/account_controller.dart';

/// Answers true once the account is gone.
Future<bool> showDeleteAccountDialog(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    ) ??
    false;

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  static const _word = 'DELETE';
  final _typed = TextEditingController();
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(accountControllerProvider).deleteAccount();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ready = !_busy && _typed.text.trim().toUpperCase() == _word;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Delete your account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Your profile, rides, live links, emergency contacts and any group with nobody else in it are deleted from REPSI and from this phone. This can't be undone.\n\nWant to keep your rides? Export them first.",
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _typed,
              enabled: !_busy,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Type $_word to confirm',
              ),
            ),
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Text(
                  "That didn't work, and nothing on this phone was deleted. Check your connection and try again.",
                  style: t.bodySmall?.copyWith(color: AppColors.danger),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: ready ? _delete : null,
            child: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'Delete account',
                    style: TextStyle(color: ready ? AppColors.danger : null),
                  ),
          ),
        ],
      ),
    );
  }
}
