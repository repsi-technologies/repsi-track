import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/route_sketch.dart';
import '../../../core/widgets/states.dart';
import '../application/rides_providers.dart';
import '../domain/ride_models.dart';

class RideSummaryScreen extends ConsumerWidget {
  const RideSummaryScreen({super.key, required this.rideId});
  final String rideId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ride = ref.watch(rideByIdProvider(rideId));
    return Scaffold(
      body: ride.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorState(
          message: 'Couldn\'t load this ride',
          onRetry: () => ref.invalidate(rideByIdProvider(rideId)),
        ),
        data: (r) => r == null
            ? Scaffold(
                appBar: AppBar(),
                body: const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Ride not found',
                  message: 'It may still be syncing from another device.',
                ),
              )
            : _Summary(ride: r),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.ride});
  final RideRecord ride;

  void _share(BuildContext context) {
    final text =
        'I rode ${Fmt.km(ride.distanceM)} km in ${Fmt.durationShort(ride.movingTime)} '
        '(avg ${Fmt.kmh(ride.avgSpeedMps)} km/h, ${ride.elevationGainM.round()} m climb) with REPSI TRACK 🔥';
    SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final mapH = (MediaQuery.sizeOf(context).height * 0.38).clamp(220.0, 380.0);
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: mapH,
          backgroundColor: AppColors.ink,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Close',
            onPressed: () =>
                context.canPop() ? context.pop() : context.go(Routes.home),
          ),
          actions: [
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => _share(context),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            // A ride finished before the first GPS fix has no route to draw.
            background: ride.route.isEmpty
                ? const ColoredBox(
                    color: AppColors.surface,
                    child: Center(
                      child: Icon(
                        Icons.gps_off_rounded,
                        size: 40,
                        color: AppColors.textMuted,
                      ),
                    ),
                  )
                : RepsiMap(
                    center: ride.route.first,
                    route: ride.route,
                    start: ride.route.first,
                    finish: ride.route.last,
                    fitRoute: true,
                    interactive: false,
                  ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(AppSpacing.page),
          sliver: SliverList.list(
            children: staggered([
              Row(
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    color: AppColors.flameBright,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'RIDE COMPLETE',
                    style: AppTypography.overline.copyWith(
                      color: AppColors.flameBright,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(ride.title, style: t.headlineSmall),
              Text(
                '${Fmt.date(ride.startedAt)} · ${Fmt.time(ride.startedAt)}',
                style: t.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xl),
              GradientCard(
                child: MetricRow(
                  children: [
                    MetricTile(
                      label: 'Distance',
                      value: Fmt.km(ride.distanceM),
                      unit: 'km',
                      size: MetricSize.medium,
                      valueColor: Colors.white,
                    ),
                    MetricTile(
                      label: 'Moving time',
                      value: Fmt.durationShort(ride.movingTime),
                      size: MetricSize.medium,
                      valueColor: Colors.white,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              RepsiCard(
                child: Column(
                  children: [
                    MetricRow(
                      children: [
                        MetricTile(
                          label: 'Avg speed',
                          value: Fmt.kmh(ride.avgSpeedMps),
                          unit: 'km/h',
                          size: MetricSize.small,
                        ),
                        MetricTile(
                          label: 'Max speed',
                          value: Fmt.kmh(ride.maxSpeedMps),
                          unit: 'km/h',
                          size: MetricSize.small,
                        ),
                        MetricTile(
                          label: 'Pace',
                          value: Fmt.durationShort(ride.pace),
                          unit: '/km',
                          size: MetricSize.small,
                        ),
                      ],
                    ),
                    const Divider(height: AppSpacing.xxl),
                    MetricRow(
                      children: [
                        MetricTile(
                          label: 'Climb',
                          value: '${ride.elevationGainM.round()}',
                          unit: 'm',
                          size: MetricSize.small,
                        ),
                        MetricTile(
                          label: 'Descent',
                          value: '${ride.elevationLossM.round()}',
                          unit: 'm',
                          size: MetricSize.small,
                        ),
                        MetricTile(
                          label: 'Calories',
                          value: '${ride.caloriesKcal ?? '—'}',
                          unit: 'kcal',
                          size: MetricSize.small,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (ride.elevationProfile.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxl),
                const SectionHeader(title: 'Elevation'),
                RepsiCard(child: ElevationChart(values: ride.elevationProfile)),
              ],
              if (ride.groupName != null) ...[
                const SizedBox(height: AppSpacing.xxl),
                const SectionHeader(title: 'Group'),
                RepsiCard(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.groups_2_rounded,
                        color: AppColors.flameBright,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          '${ride.groupName} · ${ride.groupSize} riders',
                          style: t.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xxl),
              PrimaryButton(
                label: 'Share ride',
                icon: Icons.ios_share_rounded,
                onPressed: () => _share(context),
              ),
              const SizedBox(height: AppSpacing.md),
              SecondaryButton(
                label: 'Done',
                onPressed: () => context.go(Routes.home),
              ),
              const SizedBox(height: AppSpacing.xl),
            ]),
          ),
        ),
      ],
    );
  }
}
