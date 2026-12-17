import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/repsi_logo.dart';

/// Shown when the app is launched without `--dart-define-from-file`.
class SetupNeededScreen extends StatelessWidget {
  const SetupNeededScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const RepsiLogo(height: 28),
              const Spacer(),
              Text('Backend not configured', style: t.headlineSmall),
              const SizedBox(height: AppSpacing.md),
              Text(
                'This build was started without its environment file. Run:',
                style: t.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
                  border: Border.all(color: AppColors.border),
                ),
                child: const SelectableText(
                  'flutter run --dart-define-from-file=env/dev.json',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: AppColors.flameBright,
                    fontSize: 13,
                  ),
                ),
              ),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}
