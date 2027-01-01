import 'dart:math' as math;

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
import '../../../core/widgets/route_sketch.dart';
import '../../../core/widgets/states.dart';
import '../../bikes/application/bikes_providers.dart';
import '../../bikes/presentation/bike_art.dart';
import '../../bikes/presentation/garage_screen.dart';
import '../../watch/presentation/watch_heart_rate_card.dart';
import '../application/rides_providers.dart';
import '../domain/ride_models.dart';
import 'ride_name_sheet.dart';

class RideSummaryScreen extends ConsumerWidget {
  const RideSummaryScreen({super.key, required this.rideId});
  final String rideId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ride = ref.watch(rideByIdProvider(rideId));
    return Scaffold(
      body: ride.when(
        // Rides are re-read after every upload; keep showing them.
        skipLoadingOnReload: true,
        loading: () => const LoadingView(),
        error: (e, _) => ErrorState(
          message: 'Couldn\'t load this ride',
          onRetry: () => ref.invalidate(rideByIdProvider(rideId)),
        ),
        data: (r) => r == null
            ? Scaffold(
                appBar: AppBar(),
                body: const EmptyState(
                  title: 'Ride not found',
                  message: 'It may still be syncing from another device.',
                ),
              )
            : _Summary(ride: r),
      ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.ride});
  final RideRecord ride;

  void _share(BuildContext context) {
    final text =
        'I rode ${Fmt.km(ride.distanceM)} km in ${Fmt.durationShort(ride.movingTime)} '
        '(avg ${Fmt.kmh(ride.avgSpeedMps)} km/h, ${ride.elevationGainM.round()} m climb) with REPSI TRACK';
    SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final mapH = (MediaQuery.sizeOf(context).height * 0.48).clamp(240.0, 460.0);
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: mapH,
          backgroundColor: AppColors.ink,
          automaticallyImplyLeading: false,
          titleSpacing: AppSpacing.md,
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              MapButton(
                icon: Icons.close_rounded,
                tooltip: 'Close',
                onTap: () =>
                    context.canPop() ? context.pop() : context.go(Routes.home),
              ),
              if (ride.hasDistance)
                MapButton(
                  icon: Icons.ios_share_rounded,
                  tooltip: 'Share',
                  onTap: () => _share(context),
                ),
            ],
          ),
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
                    center: ride.route.start!,
                    route: ride.route,
                    start: ride.route.start,
                    finish: ride.route.end,
                    fitRoute: true,
                    interactive: false,
                  ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(AppSpacing.page),
          sliver: SliverList.list(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      ride.title,
                      style: t.headlineMedium?.copyWith(
                        color: ride.isNamed || ride.attempt != null
                            ? null
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: ride.isNamed ? 'Rename' : 'Name this ride',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => renameRide(context, ref, ride),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${Fmt.date(ride.startedAt)}, ${Fmt.time(ride.startedAt)}',
                style: t.bodyMedium,
              ),
              if (ride.groupName != null)
                Text(
                  'With ${ride.groupName}, ${ride.groupSize} riders',
                  style: t.bodyMedium,
                ),
              _RideBike(ride: ride),
              const SizedBox(height: AppSpacing.xxxl),
              if (!ride.hasDistance) ...[
                const EmptyState(
                  compact: true,
                  title: 'No distance recorded',
                  message:
                      'This ride stayed in one place, so there is no speed or '
                      'climb to show.',
                ),
                const SizedBox(height: AppSpacing.xxl),
                SecondaryButton(
                  label: 'Done',
                  onPressed: () => context.go(Routes.home),
                ),
              ] else
                ..._ridden(context),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ],
    );
  }

  /// Everything measured on a ride that went somewhere.
  List<Widget> _ridden(BuildContext context) => [
    MetricTile(
      label: 'Distance',
      value: Fmt.km(ride.distanceM),
      unit: 'km',
      size: MetricSize.large,
    ),
    const SizedBox(height: AppSpacing.xxl),
    if (ride.attempt != null)
      _numbers([('Start to finish', Fmt.duration(ride.elapsedTime), null)]),
    _numbers([
      ('Moving time', Fmt.durationShort(ride.movingTime), null),
      ('Average speed', Fmt.kmh(ride.avgSpeedMps), 'km/h'),
    ]),
    _numbers([
      ('Fastest', Fmt.kmh(ride.maxSpeedMps), 'km/h'),
      ('Pace', Fmt.pace(ride.pace), '/km'),
    ]),
    _numbers([
      ('Climbed', '${ride.elevationGainM.round()}', 'm'),
      ('Descended', '${ride.elevationLossM.round()}', 'm'),
    ]),
    if (ride.caloriesKcal != null)
      _numbers([('Calories', '${ride.caloriesKcal}', 'kcal')])
    else
      InfoRow(
        icon: Icons.local_fire_department_outlined,
        text: 'Add your weight to your profile to see calories.',
        actionLabel: 'Profile',
        onAction: () => context.go(Routes.profile),
      ),
    if (ride.elevationProfile.isNotEmpty) ...[
      const SizedBox(height: AppSpacing.xl),
      const SectionHeader(title: 'Elevation'),
      const SizedBox(height: AppSpacing.sm),
      ElevationChart(values: ride.elevationProfile, height: 120),
      const SizedBox(height: AppSpacing.md),
      MetricRow(
        children: [
          MetricTile(
            label: 'Lowest',
            value: '${ride.elevationProfile.reduce(math.min).round()}',
            unit: 'm',
            size: MetricSize.small,
          ),
          MetricTile(
            label: 'Highest',
            value: '${ride.elevationProfile.reduce(math.max).round()}',
            unit: 'm',
            size: MetricSize.small,
          ),
        ],
      ),
    ],
    WatchHeartRateCard(
      from: ride.startedAt,
      to: ride.startedAt.add(ride.elapsedTime),
    ),
    const SizedBox(height: AppSpacing.section),
    PrimaryButton(label: 'Share ride', onPressed: () => _share(context)),
    const SizedBox(height: AppSpacing.md),
    if (ride.onThisPhone) ...[
      SecondaryButton(
        label: ride.attempt == null ? 'Export GPX or KML' : 'Log and export',
        onPressed: () => context.push(Routes.rideLog(ride.id)),
      ),
      const SizedBox(height: AppSpacing.md),
    ],
    if (ride.distanceM >= 1000) ...[
      SecondaryButton(
        label: 'Certificate',
        onPressed: () => context.push(Routes.certificate(ride.id)),
      ),
      const SizedBox(height: AppSpacing.md),
    ],
    SecondaryButton(label: 'Done', onPressed: () => context.go(Routes.home)),
  ];

  /// One line of up to two numbers under a rule.
  Widget _numbers(List<(String, String, String?)> items) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: Column(
      children: [
        const Divider(),
        const SizedBox(height: AppSpacing.lg),
        MetricRow(
          children: [
            for (final (label, value, unit) in items)
              MetricTile(label: label, value: value, unit: unit),
          ],
        ),
      ],
    ),
  );
}

/// The bike the ride was on, and a way to change it. Hidden for riders
/// without bikes.
class _RideBike extends ConsumerWidget {
  const _RideBike({required this.ride});
  final RideRecord ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bikes = ref.watch(bikesProvider).value ?? const [];
    if (bikes.isEmpty) return const SizedBox.shrink();
    final bike = ref.watch(bikeByIdProvider(ride.bikeId));
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: InkWell(
        onTap: () async {
          final id = await showBikePicker(
            context,
            bikes: bikes,
            selected: bike?.id,
          );
          if (id == null) return;
          try {
            await ref
                .read(rideEditorProvider)
                .setBike(ride.id, id.isEmpty ? null : id);
          } catch (_) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Couldn\'t change the bike. Try again online.'),
              ),
            );
          }
        },
        child: Row(
          children: [
            if (bike != null)
              BikePicture(bike: bike, width: 56)
            else
              const Icon(Icons.pedal_bike_rounded, color: AppColors.textMuted),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                bike?.name ?? 'Which bike? Tap to add it',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const Icon(Icons.expand_more_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
