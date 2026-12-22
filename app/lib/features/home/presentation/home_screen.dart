import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/repsi_logo.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../core/widgets/slash.dart';
import '../../groups/application/groups_providers.dart';
import '../../notifications/application/notifications_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../../rides/application/rides_providers.dart';
import '../../rides/domain/ride_models.dart';
import '../../rides/presentation/ride_card.dart';
import '../../sharing/application/share_controller.dart';
import '../../sharing/presentation/share_link.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../updates/presentation/update_banner.dart';
import 'gps_line.dart';
import 'weekly_goal.dart';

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
    final bests = ref.watch(rideBestsProvider);
    final sharing = ref.watch(shareControllerProvider).sharing;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myGroupsProvider);
          ref.invalidate(myProfileProvider);
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Hero(
              photo: rec.active ? RidePhotos.pov : RidePhotos.golden,
              unread: unread,
              child: rec.active
                  ? _ActiveRide(
                      ride: rec,
                      onOpen: () => context.push(Routes.liveRide),
                    )
                  : _StartRide(
                      greeting: _greeting(),
                      name: name,
                      onStart: () => context.push(Routes.startRide),
                    ),
            ),
            _Page(
              children: [
                if (pending > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.lg),
                    child: InfoRow(
                      icon: Icons.cloud_upload_outlined,
                      text:
                          '$pending ${pending == 1 ? 'point' : 'points'} saved on this phone, not uploaded yet',
                    ),
                  ),
                const UpdateBanner(),
                if (week != null) ...[
                  const SizedBox(height: AppSpacing.section),
                  SectionHeader(
                    title: 'This week',
                    actionLabel: 'All stats',
                    onAction: () => context.push(Routes.analytics),
                  ),
                  const SizedBox(height: AppSpacing.sm),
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
                      MetricTile(
                        label: 'Climbed',
                        value: '${week.elevationM.round()}',
                        unit: 'm',
                        size: MetricSize.small,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  WeeklyGoal(km: week.totalKm),
                  const SizedBox(height: AppSpacing.lg),
                  BarChart(
                    values: week.dayKm,
                    labels: week.dayLabels,
                    highlightIndex: DateTime.now().weekday - 1,
                  ),
                ],
                const SizedBox(height: AppSpacing.section),
                SectionHeader(
                  title: 'Recent rides',
                  actionLabel: 'See all',
                  onAction: () => context.go(Routes.rides),
                ),
                rides.when(
                  // Rides are re-read after every upload; keep showing them.
                  skipLoadingOnReload: true,
                  data: (list) => list.isEmpty
                      ? Text(
                          'Your rides will appear here after your first ride.',
                          style: t.bodyMedium,
                        )
                      : DividedColumn(
                          children: [
                            for (final r in list.take(2)) RideCard(ride: r),
                          ],
                        ),
                  loading: () => const SizedBox(
                    height: 80,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) =>
                      Text('Couldn\'t load rides', style: t.bodyMedium),
                ),
                if (!bests.isEmpty) ...[
                  const SizedBox(height: AppSpacing.section),
                  const SectionHeader(title: 'Your best rides'),
                  _Bests(bests: bests),
                ],
                const SizedBox(height: AppSpacing.section),
                SettingsGroup(
                  title: 'Go further',
                  children: [
                    SettingsTile(
                      icon: Icons.add_road_rounded,
                      title: 'Journeys',
                      subtitle: 'Coimbatore to Chennai? Plan it, track it',
                      onTap: () => context.push(Routes.journeys),
                    ),
                    SettingsTile(
                      icon: Icons.local_fire_department_outlined,
                      title: 'Popular routes',
                      subtitle: 'Where riders around you ride most',
                      onTap: () => context.push(Routes.popular),
                    ),
                    SettingsTile(
                      icon: Icons.pedal_bike_rounded,
                      title: 'Your bikes',
                      onTap: () => context.push(Routes.garage),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.section),
                SettingsGroup(
                  title: 'Ride together',
                  children: [
                    if (groups.isNotEmpty)
                      SettingsTile(
                        icon: Icons.groups_2_outlined,
                        title: groups.first.name,
                        subtitle: groups.first.isLeader
                            ? 'You lead this group'
                            : 'Your group',
                        onTap: () =>
                            context.push(Routes.liveGroup(groups.first.id)),
                      ),
                    // Always empty until discovery is built (Stage 8).
                    if (ref.watch(previewDataProvider))
                      SettingsTile(
                        icon: Icons.radar_rounded,
                        title: 'Nearby riders',
                        subtitle: nearby.isEmpty
                            ? 'Only when you choose to be found'
                            : '${nearby.length} riders around you',
                        onTap: () => context.push(Routes.nearby),
                      ),
                    SettingsTile(
                      icon: Icons.share_location_rounded,
                      title: sharing ? 'Sharing live' : 'Share live',
                      subtitle: sharing
                          ? 'Your link is on'
                          : 'Send a link so family can follow your ride',
                      onTap: () => shareLiveNow(context, ref),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.section),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Page gutter, and a readable width on tablets and desktop.
class _Page extends StatelessWidget {
  const _Page({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ReadableWidth.max),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// Full-bleed photo with the one thing to do right now on top of it.
class _Hero extends ConsumerWidget {
  const _Hero({required this.photo, required this.unread, required this.child});
  final String photo;
  final int unread;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final height = (MediaQuery.sizeOf(context).height * 0.66).clamp(
      400.0,
      680.0,
    );
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PhotoBackdrop(asset: photo, alignment: const Alignment(0.2, -0.5)),
          SafeArea(
            bottom: false,
            child: _Page(
              children: [
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const RepsiLogo(height: 22),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Safety centre',
                      color: AppColors.text,
                      onPressed: () => context.push(Routes.safety),
                      icon: const Icon(Icons.health_and_safety_outlined),
                    ),
                    // Always empty until push messages are built (Stage 8).
                    if (ref.watch(previewDataProvider))
                      IconButton(
                        tooltip: 'Notifications',
                        color: AppColors.text,
                        onPressed: () => context.push(Routes.notifications),
                        icon: Badge(
                          isLabelVisible: unread > 0,
                          backgroundColor: AppColors.text,
                          textColor: AppColors.ink,
                          label: Text('$unread'),
                          child: const Icon(Icons.notifications_none_rounded),
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StartRide extends StatelessWidget {
  const _StartRide({
    required this.greeting,
    required this.name,
    required this.onStart,
  });
  final String greeting;
  final String? name;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final line in [greeting, ?name])
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            line.toUpperCase(),
            semanticsLabel: line,
            style: AppTypography.hero,
          ),
        ),
      const SizedBox(height: AppSpacing.xl),
      PrimaryButton(
        label: 'START RIDE',
        height: AppSpacing.rideControl,
        onPressed: onStart,
      ),
      const GpsLine(),
    ],
  );
}

/// Personal bests; each opens its ride.
class _Bests extends StatelessWidget {
  const _Bests({required this.bests});
  final RideBests bests;

  @override
  Widget build(BuildContext context) => MetricRow(
    children: [
      for (final (ride, label, value, unit) in [
        (bests.longest, 'Longest', Fmt.km(bests.longest?.distanceM ?? 0), 'km'),
        (
          bests.fastest,
          'Best average',
          Fmt.kmh(bests.fastest?.avgSpeedMps ?? 0),
          'km/h',
        ),
        (
          bests.mostClimb,
          'Most climbing',
          '${bests.mostClimb?.elevationGainM.round() ?? 0}',
          'm',
        ),
      ])
        if (ride != null)
          InkWell(
            onTap: () => context.push(Routes.rideSummary(ride.id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: MetricTile(
                label: label,
                value: value,
                unit: unit,
                size: MetricSize.small,
              ),
            ),
          ),
    ],
  );
}

/// Replaces the start button while a ride is recording, paused or recovered.
class _ActiveRide extends StatelessWidget {
  const _ActiveRide({required this.ride, required this.onOpen});
  final RecorderState ride;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final recording = ride.phase == RecorderPhase.recording && !ride.stale;
    final (title, action) = ride.stale
        ? ('Unfinished ride', 'FINISH OR RESUME')
        : recording
        ? ('Recording your ride', 'OPEN RIDE')
        : ('Ride paused', 'OPEN RIDE');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SlashMark(color: recording ? AppColors.flame : AppColors.textMuted),
            const SizedBox(width: AppSpacing.sm),
            Text(title, style: t.titleLarge),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        MetricTile(
          label: 'Distance so far',
          value: Fmt.km(ride.distanceM, decimals: 2),
          unit: 'km',
          size: MetricSize.large,
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: action,
          height: AppSpacing.rideControl,
          onPressed: onOpen,
        ),
      ],
    );
  }
}
