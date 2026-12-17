import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/di/providers.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/status.dart';
import '../application/preflight.dart';

class StartRideScreen extends ConsumerWidget {
  const StartRideScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final pre = ref.watch(preflightProvider);
    final opts = ref.watch(rideOptionsProvider);
    final preview = ref.watch(previewDataProvider);

    void start() {
      if (preview) {
        context.pushReplacement(Routes.liveRide);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Ride recording is being finished (Stage 4). Checks above are live.',
            ),
          ),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Start ride')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(preflightProvider),
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Pre-ride check', style: t.titleMedium),
                        ),
                        IconButton(
                          tooltip: 'Run checks again',
                          onPressed: () => ref.invalidate(preflightProvider),
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    pre.when(
                      loading: () => RepsiCard(
                        child: Row(
                          children: [
                            const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.lg),
                            Expanded(
                              child: Text(
                                'Getting a GPS fix… stand under open sky for the best signal.',
                                style: t.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                      error: (e, _) => RepsiCard(
                        child: Text('Checks failed: $e', style: t.bodySmall),
                      ),
                      data: (r) => RepsiCard(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < r.checks.length; i++) ...[
                              if (i > 0) const Divider(indent: 56),
                              FadeSlideIn(
                                delay: Duration(milliseconds: 50 * i),
                                child: _CheckRow(check: r.checks[i]),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (pre.value?.checks.any(
                          (c) =>
                              c.title == 'Location permission' &&
                              c.state == CheckState.fail,
                        ) ??
                        false) ...[
                      const SizedBox(height: AppSpacing.md),
                      SecondaryButton(
                        label: 'Allow location',
                        icon: Icons.my_location_rounded,
                        onPressed: () async {
                          final s = await Permission.locationWhenInUse
                              .request();
                          if (s.isPermanentlyDenied) await openAppSettings();
                          ref.invalidate(preflightProvider);
                        },
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                    Text('This ride', style: t.titleMedium),
                    const SizedBox(height: AppSpacing.sm),
                    RepsiCard(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            value: opts.discovery,
                            onChanged: (v) => ref
                                .read(rideOptionsProvider.notifier)
                                .set(opts.copyWith(discovery: v)),
                            secondary: const Icon(
                              Icons.radar_rounded,
                              color: AppColors.flameBright,
                            ),
                            title: const Text('Find riders heading my way'),
                            subtitle: const Text(
                              'Others see only your first name and rough distance',
                            ),
                          ),
                          const Divider(indent: 72),
                          SwitchListTile(
                            value: opts.shareLink,
                            onChanged: (v) => ref
                                .read(rideOptionsProvider.notifier)
                                .set(opts.copyWith(shareLink: v)),
                            secondary: const Icon(
                              Icons.share_location_rounded,
                              color: AppColors.flameBright,
                            ),
                            title: const Text('Create a live link'),
                            subtitle: const Text('Expires when the ride ends'),
                          ),
                          const Divider(indent: 72),
                          SwitchListTile(
                            value: opts.keepScreenOn,
                            onChanged: (v) => ref
                                .read(rideOptionsProvider.notifier)
                                .set(opts.copyWith(keepScreenOn: v)),
                            secondary: const Icon(
                              Icons.light_mode_outlined,
                              color: AppColors.flameBright,
                            ),
                            title: const Text('Keep screen on'),
                            subtitle: const Text('Uses more battery'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                AppSpacing.lg,
              ),
              child: PrimaryButton(
                label: 'START RIDE',
                icon: Icons.play_arrow_rounded,
                height: AppSpacing.rideControl,
                onPressed: (pre.value?.canStart ?? false) || preview
                    ? start
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check});
  final PreflightCheck check;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (check.state) {
      CheckState.ok => (Icons.check_circle_rounded, AppColors.success),
      CheckState.warn => (Icons.error_rounded, AppColors.warning),
      CheckState.fail => (Icons.cancel_rounded, AppColors.danger),
    };
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(check.title),
      subtitle: Text(check.detail),
      trailing: check.title == 'GPS signal' && check.state == CheckState.ok
          ? const StatusPill(
              label: 'Locked',
              color: AppColors.success,
              dense: true,
            )
          : null,
    );
  }
}
