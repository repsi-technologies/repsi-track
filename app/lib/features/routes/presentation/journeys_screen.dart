import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/states.dart';
import '../../../core/models/route_line.dart';
import '../../rides/application/preflight.dart';
import '../application/routes_providers.dart';
import 'offline_map_tile.dart';
import '../domain/journey.dart';

/// Journeys the rider set out to do (ADR-027), and the way to plan one.
class JourneysScreen extends ConsumerWidget {
  const JourneysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journeys = ref.watch(journeysProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Journeys'),
        actions: [
          IconButton(
            tooltip: 'Popular routes',
            icon: const Icon(Icons.local_fire_department_outlined),
            onPressed: () => context.push(Routes.popular),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.journeyNew),
        icon: const Icon(Icons.add_road_rounded),
        label: const Text('Plan a journey'),
      ),
      body: journeys.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorState(
          message: 'Couldn\'t load your journeys',
          onRetry: () => ref.invalidate(journeysProvider),
        ),
        data: (list) => list.isEmpty
            ? EmptyState(
                title: 'Where to?',
                message: 'Pick a start and a destination, like Coimbatore to Chennai, and a date to arrive. REPSI counts your rides along the way and tells you how much a day it takes.',
                actionLabel: 'Plan a journey',
                onAction: () => context.push(Routes.journeyNew),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.md,
                  AppSpacing.page,
                  96,
                ),
                children: [
                  DividedColumn(
                    children: [for (final j in list) _JourneyRow(journey: j)],
                  ),
                ],
              ),
      ),
    );
  }
}

class _JourneyRow extends ConsumerWidget {
  const _JourneyRow({required this.journey});
  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final p = ref.watch(journeyProgressProvider(journey.id));
    return InkWell(
      onTap: () => context.push(Routes.journey(journey.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(journey.name, style: t.titleSmall),
            Text(
              [
                '${Fmt.km(journey.distanceM, decimals: 0)} km',
                'by ${Fmt.date(journey.finishBy)}',
                if (journey.groupName != null) 'with ${journey.groupName}',
              ].join(' · '),
              style: t.bodySmall,
            ),
            if (p != null) ...[
              const SizedBox(height: AppSpacing.md),
              JourneyBar(fraction: p.fraction),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${Fmt.km(p.riddenM)} km ridden · ${Fmt.km(p.remainingM)} km to go',
                style: t.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Progress as a thin bar: white for what's done. Orange marks the current
/// journey's line on the map, not this.
class JourneyBar extends StatelessWidget {
  const JourneyBar({super.key, required this.fraction});
  final double fraction;

  @override
  Widget build(BuildContext context) => Semantics(
    value: '${(fraction * 100).round()} percent',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: LinearProgressIndicator(
        value: fraction,
        minHeight: 6,
        color: AppColors.text,
        backgroundColor: AppColors.surfaceHigh,
      ),
    ),
  );
}

/// One journey: the route, where the rider stands, what each day takes,
/// and the group's riders.
class JourneyScreen extends ConsumerWidget {
  const JourneyScreen({super.key, required this.journeyId});
  final String journeyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final journeys = ref.watch(journeysProvider);
    final j = ref.watch(journeyByIdProvider(journeyId));
    final p = ref.watch(journeyProgressProvider(journeyId));
    if (j == null || p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: journeys.isLoading
            ? const LoadingView()
            : const EmptyState(
                title: 'Journey not found',
                message: 'It may have been ended.',
              ),
      );
    }
    final daily = p.dailyNeededM;
    return Scaffold(
      appBar: AppBar(
        title: Text(j.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v != 'end') return;
              await ref.read(journeyControllerProvider).end(j.id);
              if (context.mounted) context.pop();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'end', child: Text('End this journey')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.section),
        children: [
          SizedBox(
            height: 260,
            child: j.route.length < 2
                ? const ColoredBox(color: AppColors.surface)
                : RepsiMap(
                    center: j.from.point,
                    route: RouteLine.through(j.route),
                    start: j.from.point,
                    finish: j.to.point,
                    fitRoute: true,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${j.from.shortLabel} → ${j.to.shortLabel}',
                  style: t.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(p.message, style: t.headlineSmall),
                if (j.route.length > 1 && !p.done) ...[
                  const SizedBox(height: AppSpacing.xl),
                  PrimaryButton(
                    label: 'Ride this route',
                    icon: Icons.route_rounded,
                    onPressed: () {
                      final o = ref.read(rideOptionsProvider);
                      ref
                          .read(rideOptionsProvider.notifier)
                          .set(o.copyWith(journeyId: () => j.id));
                      context.push(Routes.startRide);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OfflineMapTile(journey: j),
                ],
                const SizedBox(height: AppSpacing.xl),
                JourneyBar(fraction: p.fraction),
                const SizedBox(height: AppSpacing.sm),
                _Milestones(reached: p.milestone),
                const SizedBox(height: AppSpacing.xl),
                MetricRow(
                  children: [
                    MetricTile(
                      label: 'Ridden',
                      value: Fmt.km(p.riddenM),
                      unit: 'km',
                    ),
                    MetricTile(
                      label: 'To go',
                      value: Fmt.km(p.remainingM),
                      unit: 'km',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                const Divider(),
                const SizedBox(height: AppSpacing.lg),
                MetricRow(
                  children: [
                    MetricTile(
                      label: 'A day from today',
                      value: daily == null ? '–' : Fmt.km(daily, decimals: 0),
                      unit: daily == null ? null : 'km',
                    ),
                    MetricTile(
                      label: 'Days left',
                      value: '${p.daysLeft}',
                      unit: 'of ${p.totalDays}',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  p.aheadM >= 0
                      ? '${Fmt.km(p.aheadM)} km ahead of an even pace.'
                      : '${Fmt.km(-p.aheadM)} km behind an even pace.',
                  style: t.bodySmall,
                ),
                Text(
                  'Rides count from ${Fmt.date(j.startsOn)} when they follow the route (within 3 km).',
                  style: t.bodySmall,
                ),
                if (j.groupId != null) ...[
                  const SizedBox(height: AppSpacing.section),
                  SectionHeader(title: j.groupName ?? 'Group'),
                  _GroupProgress(journey: j),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Milestones extends StatelessWidget {
  const _Milestones({required this.reached});
  final int reached;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final m in const [10, 25, 50, 75, 100])
          Text(
            '$m%',
            style: t.labelSmall?.copyWith(
              color: m <= reached ? AppColors.text : AppColors.textDisabled,
              fontWeight: m <= reached ? FontWeight.w700 : null,
            ),
          ),
      ],
    );
  }
}

class _GroupProgress extends ConsumerWidget {
  const _GroupProgress({required this.journey});
  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final members = ref.watch(journeyMembersProvider(journey.id));
    return members.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: LinearProgressIndicator(),
      ),
      error: (_, _) => const InfoRow(
        icon: Icons.cloud_off_rounded,
        text: 'The group\'s progress needs a connection.',
      ),
      data: (list) => list.isEmpty
          ? Text(
              'Riders of the group show here once they ride along the route.',
              style: t.bodySmall,
            )
          : DividedColumn(
              children: [
                for (final m in [
                  ...list,
                ]..sort((a, b) => b.riddenM.compareTo(a.riddenM)))
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                m.isMe ? '${m.name} (you)' : m.name,
                                style: t.titleSmall,
                              ),
                            ),
                            Text(
                              '${Fmt.km(m.riddenM)} km',
                              style: t.bodyMedium,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        JourneyBar(
                          fraction: journey.distanceM == 0
                              ? 0
                              : (m.riddenM / journey.distanceM).clamp(0, 1),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
