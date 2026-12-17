import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../application/update_providers.dart';
import '../domain/app_update.dart';

/// Opens the download (installed apps) or reloads into the new build (web).
Future<void> installUpdate(AppUpdate u) => launchUrl(
  u.url,
  mode: u.reload ? LaunchMode.platformDefault : LaunchMode.externalApplication,
  webOnlyWindowName: u.reload ? '_self' : null,
);

/// "Update available" card; renders nothing when the app is current.
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(appUpdateProvider).value;
    if (u == null) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColors.flameSoft,
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          border: Border.all(color: AppColors.flame.withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.system_update_alt_rounded,
              color: AppColors.flameBright,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Update available', style: t.titleSmall),
                  Text(
                    u.reload
                        ? 'A new version of REPSI TRACK is live.'
                        : 'Version ${u.version} is ready to install.',
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilledButton(
              onPressed: () => installUpdate(u),
              child: Text(u.reload ? 'Reload' : 'Update'),
            ),
          ],
        ),
      ),
    );
  }
}
