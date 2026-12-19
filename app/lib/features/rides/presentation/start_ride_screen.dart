import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/foundation.dart';

import '../../../core/di/providers.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../sharing/application/share_controller.dart';
import '../../sharing/presentation/share_link.dart';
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
    final sharing = ref.watch(shareControllerProvider);
    final here = pre.value?.position;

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

    final ready = (pre.value?.canStart ?? false) || preview;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(preflightProvider),
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.page,
                  ),
                  children: [
                    Text(
                      ready
                          ? 'READY TO RIDE'
                          : pre.isLoading
                          ? 'CHECKING GPS'
                          : 'NOT READY YET',
                      style: t.displayLarge,
                    ),
                    if (here != null) ...[
                      const SizedBox(height: AppSpacing.xl),
                      SizedBox(
                        height: 180,
                        child: RepsiMap(
                          // A new place needs a new camera.
                          key: ValueKey(here),
                          center: here,
                          zoom: 14.5,
                          me: here,
                          interactive: false,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                    pre.when(
                      loading: () => const InfoRow(
                        icon: Icons.satellite_alt_rounded,
                        text: 'Stand under open sky for the best signal.',
                      ),
                      error: (e, _) => const InfoRow(
                        icon: Icons.error_outline_rounded,
                        color: AppColors.danger,
                        text: "Couldn't run the checks on this device. Pull down to try again.",
                      ),
                      data: (r) => DividedColumn(
                        children: [
                          for (final check in r.checks) _CheckRow(check: check),
                        ],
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
                                      ? 'Location is blocked for this site. Click the icon left of the address bar, open Site settings, and set Location to Allow, then refresh.'
                                      : 'Allow location for REPSI TRACK in your system settings.',
                                ),
                              ),
                            );
                          }
                          ref.invalidate(preflightProvider);
                        },
                      ),
                    ],
                    const SizedBox(height: AppSpacing.section),
                    const SectionHeader(title: 'This ride'),
                    if (sharing.canShare) ...[
                      SettingsTile(
                        icon: Icons.share_location_rounded,
                        title: sharing.sharing ? 'Sharing live' : 'Share live',
                        subtitle: sharing.sharing
                            ? 'Your link goes live when you start'
                            : 'Send a link now; it goes live when you start',
                        onTap: () => shareLiveNow(context, ref),
                      ),
                      const Divider(),
                    ],
                    SwitchListTile(
                      value: opts.keepScreenOn,
                      onChanged: (v) => ref
                          .read(rideOptionsProvider.notifier)
                          .set(opts.copyWith(keepScreenOn: v)),
                      title: const Text('Keep screen on'),
                      subtitle: const Text(
                        'While the ride is recording and on screen. Uses more battery.',
                      ),
                    ),
                    const Divider(),
                    SwitchListTile(
                      value: opts.discovery,
                      onChanged: (v) => ref
                          .read(rideOptionsProvider.notifier)
                          .set(opts.copyWith(discovery: v)),
                      title: const Text('Find riders heading my way'),
                      subtitle: const Text(
                        'Others see only your first name and rough distance.',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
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
                height: AppSpacing.rideControl,
                onPressed: ready ? start : null,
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
      CheckState.ok => (Icons.check_rounded, AppColors.text),
      CheckState.warn => (Icons.error_outline_rounded, AppColors.warning),
      CheckState.fail => (Icons.close_rounded, AppColors.danger),
    };
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(check.title),
      subtitle: Text(check.detail),
    );
  }
}
