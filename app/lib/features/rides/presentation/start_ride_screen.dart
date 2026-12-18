import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/foundation.dart';

import '../../../core/di/providers.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/status.dart';
import '../../tracking/application/location_access_providers.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../tracking/domain/location_access.dart';
import '../application/preflight.dart';

class StartRideScreen extends ConsumerWidget {
  const StartRideScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final pre = ref.watch(preflightProvider);
    final opts = ref.watch(rideOptionsProvider);
    final preview = ref.watch(previewDataProvider);

    final canRecord = ref.watch(recordingSupportedProvider);

    Future<void> start() async {
      final messenger = ScaffoldMessenger.of(context);
      if (!canRecord) {
        if (preview) {
          context.pushReplacement(Routes.liveRide);
          return;
        }
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Rides are recorded in the REPSI TRACK phone app. Install it from the Releases page.',
            ),
          ),
        );
        return;
      }
      try {
        await ref
            .read(rideRecorderProvider.notifier)
            .start(discovery: opts.discovery);
        if (context.mounted) context.pushReplacement(Routes.liveRide);
      } on RideStartException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
        ref.invalidate(preflightProvider);
      } on StateError {
        if (context.mounted) context.pushReplacement(Routes.liveRide);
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
                        child: Text(
                          "Couldn't run the checks on this device. Tap refresh to try again.",
                          style: t.bodySmall,
                        ),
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
                    if (pre.value?.locationAccess
                        case LocationAccess.denied ||
                            LocationAccess.blocked) ...[
                      const SizedBox(height: AppSpacing.md),
                      SecondaryButton(
                        label: 'Allow location',
                        icon: Icons.my_location_rounded,
                        onPressed: () async {
                          final loc = ref.read(locationAccessServiceProvider);
                          final access = await loc.request();
                          if (access == LocationAccess.blocked &&
                              !(await loc.openSettings()) &&
                              context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  kIsWeb
                                      ? 'Location is blocked for this site. Click the icon left of the address bar → Site settings → Location → Allow, then refresh.'
                                      : 'Allow location for REPSI TRACK in your system settings.',
                                ),
                              ),
                            );
                          }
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
