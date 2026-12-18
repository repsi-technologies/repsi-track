import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/repsi_logo.dart';
import '../../../core/widgets/status.dart';
import '../../groups/application/groups_providers.dart';
import '../../notifications/application/notifications_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../../rides/application/rides_providers.dart';
import '../../rides/presentation/ride_card.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../updates/presentation/update_banner.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final name = ref
        .watch(myProfileProvider)
        .value
        ?.displayName
        .split(' ')
        .first;
    final week = ref.watch(weeklyStatsProvider);
    final rides = ref.watch(rideHistoryProvider);
    final groups = ref.watch(myGroupsProvider).value ?? const [];
    final unread = ref
        .watch(notificationsProvider)
        .where((n) => n.unread)
        .length;
    final pending = ref.watch(pendingPointCountProvider).value ?? 0;
    final nearby = ref.watch(previewNearbyRidersProvider);
    // Home is the first foreground screen after launch: pick up a ride the
    // app was closed in the middle of.
    ref.watch(rideRecoveryProvider);
    final rec = ref.watch(rideRecorderProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myGroupsProvider);
            ref.invalidate(myProfileProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.md,
              AppSpacing.page,
              AppSpacing.xxxl,
            ),
            children: staggered([
              Row(
                children: [
                  const RepsiLogo(height: 22),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Safety centre',
                    onPressed: () => context.push(Routes.safety),
                    icon: const Icon(Icons.health_and_safety_outlined),
                  ),
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => context.push(Routes.notifications),
                    icon: Badge(
                      isLabelVisible: unread > 0,
                      backgroundColor: AppColors.flame,
                      label: Text('$unread'),
                      child: const Icon(Icons.notifications_none_rounded),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const UpdateBanner(),
              Text(
                '${_greeting()}${name == null ? '' : ', $name'}',
                style: t.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text('Ready when you are.', style: t.bodyMedium),
              const SizedBox(height: AppSpacing.xl),
              rec.active
                  ? _ActiveRideCard(
                      ride: rec,
                      onOpen: () => context.push(Routes.liveRide),
                    )
                  : _StartRideHero(
                      onStart: () => context.push(Routes.startRide),
                    ),
              if (pending > 0) ...[
                const SizedBox(height: AppSpacing.md),
                StatusPill(
                  label:
                      '$pending points saved on this phone, not uploaded yet',
                  color: AppColors.warning,
                  icon: Icons.cloud_upload_outlined,
                ),
              ],
              const SizedBox(height: AppSpacing.xxl),
              if (week != null) ...[
                const SectionHeader(title: 'This week'),
                RepsiCard(
                  onTap: () => context.push(Routes.analytics),
                  child: Column(
                    children: [
                      MetricRow(
                        children: [
                          MetricTile(
                            label: 'Distance',
                            value: week.totalKm.toStringAsFixed(1),
                            unit: 'km',
                            size: MetricSize.small,
                          ),
                          MetricTile(
                            label: 'Rides',
                            value: '${week.rides}',
                            size: MetricSize.small,
                          ),
                          MetricTile(
                            label: 'Time',
                            value: Fmt.durationShort(week.movingTime),
                            size: MetricSize.small,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      BarChart(
                        values: week.dayKm,
                        labels: week.dayLabels,
                        highlightIndex: DateTime.now().weekday - 1,
                        height: 96,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
              ],
              if (groups.isNotEmpty) ...[
                const SectionHeader(title: 'Your group'),
                RepsiCard(
                  onTap: () => context.push(Routes.liveGroup(groups.first.id)),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.flameSoft,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusInput,
                          ),
                        ),
                        child: const Icon(
                          Icons.groups_2_rounded,
                          color: AppColors.flameBright,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(groups.first.name, style: t.titleSmall),
                            Text(
                              'Code ${groups.first.inviteCode}${groups.first.isLeader ? ' · You lead' : ''}',
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
              ],
              const SectionHeader(title: 'Ride together'),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.radar_rounded,
                      title: 'Nearby riders',
                      subtitle: nearby.isEmpty
                          ? 'Discovery is opt-in'
                          : '${nearby.length} riders around',
                      onTap: () => context.push(Routes.nearby),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.share_location_rounded,
                      title: 'Share live',
                      subtitle: 'Send a tracking link',
                      onTap: () => context.push(Routes.share),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              SectionHeader(
                title: 'Recent rides',
                actionLabel: 'See all',
                onAction: () => context.go(Routes.rides),
              ),
              ...rides.when(
                data: (list) => list.isEmpty
                    ? [
                        RepsiCard(
                          child: Row(
                            children: [
                              const Icon(
                                Icons.route_outlined,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  'Your rides will appear here after your first ride.',
                                  style: t.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ]
                    : [
                        for (final r in list.take(2))
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: RideCard(ride: r),
                          ),
                      ],
                loading: () => [
                  const SizedBox(
                    height: 80,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (e, _) => [
                  Text('Couldn\'t load rides', style: t.bodySmall),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StartRideHero extends StatelessWidget {
  const _StartRideHero({required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: 'Start ride',
      excludeSemantics: true,
      child: PhotoCard(
        asset: RidePhotos.pov,
        alignment: const Alignment(0, 0.3),
        onTap: onStart,
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'START RIDE',
                    style: t.headlineSmall?.copyWith(
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'GPS check, then go. Works offline.',
                    style: t.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                size: 40,
                color: AppColors.flameDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RepsiCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.flameBright, size: 28),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: t.titleSmall),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: t.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Replaces the Start card while a ride is recording, paused or recovered.
class _ActiveRideCard extends StatelessWidget {
  const _ActiveRideCard({required this.ride, required this.onOpen});
  final RecorderState ride;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (title, line) = ride.stale
        ? ('UNFINISHED RIDE', 'Tap to finish or resume it.')
        : ride.phase == RecorderPhase.paused
        ? (
            'RIDE PAUSED',
            '${Fmt.km(ride.distanceM, decimals: 2)} km · tap to resume',
          )
        : (
            'RIDE IN PROGRESS',
            '${Fmt.km(ride.distanceM, decimals: 2)} km · tap to open',
          );
    return Semantics(
      button: true,
      label: '$title. $line',
      excludeSemantics: true,
      child: PhotoCard(
        asset: RidePhotos.golden,
        onTap: onOpen,
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.titleLarge?.copyWith(
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    line,
                    style: t.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 32,
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}
