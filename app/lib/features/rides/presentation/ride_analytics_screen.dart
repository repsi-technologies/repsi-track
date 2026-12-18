import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/states.dart';
import '../domain/ride_models.dart';
import '../application/rides_providers.dart';

class RideAnalyticsScreen extends ConsumerWidget {
  const RideAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(weeklyStatsProvider);
    final months = ref.watch(monthlyKmProvider);
    final rides = ref.watch(rideHistoryProvider).value ?? const [];

    if (week == null || rides.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          title: 'Not enough data yet',
          message: 'Ride a few times and your weekly and monthly trends will show up here.',
        ),
      );
    }

    final longest = rides.reduce((a, b) => a.distanceM > b.distanceM ? a : b);
    final fastest = rides.reduce(
      (a, b) => a.avgSpeedMps > b.avgSpeedMps ? a : b,
    );
    final mostClimb = rides.reduce(
      (a, b) => a.elevationGainM > b.elevationGainM ? a : b,
    );
    final avgSpeed = averageSpeedMps(rides);

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.section,
        ),
        children: [
          Text(
            'STATS',
            semanticsLabel: 'Stats',
            style: Theme.of(context).textTheme.displayLarge,
          ),
          const SizedBox(height: AppSpacing.xxxl),
          MetricTile(
            label: 'This week',
            value: week.totalKm.toStringAsFixed(1),
            unit: 'km',
            size: MetricSize.large,
          ),
          const SizedBox(height: AppSpacing.xxl),
          MetricRow(
            children: [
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
          const SizedBox(height: AppSpacing.xxl),
          BarChart(
            values: week.dayKm,
            labels: week.dayLabels,
            highlightIndex: DateTime.now().weekday - 1,
          ),
          const SizedBox(height: AppSpacing.section),
          const SectionHeader(title: 'Last 6 months'),
          const SizedBox(height: AppSpacing.sm),
          BarChart(
            values: months,
            labels: _lastMonths(months.length),
            highlightIndex: months.length - 1,
          ),
          const SizedBox(height: AppSpacing.section),
          const SectionHeader(title: 'Averages'),
          const SizedBox(height: AppSpacing.sm),
          MetricRow(
            children: [
              MetricTile(
                label: 'Speed',
                value: Fmt.kmh(avgSpeed),
                unit: 'km/h',
                size: MetricSize.small,
              ),
              MetricTile(
                label: 'Ride length',
                value: Fmt.km(
                  rides.fold<double>(0, (a, r) => a + r.distanceM) /
                      rides.length,
                ),
                unit: 'km',
                size: MetricSize.small,
              ),
              MetricTile(
                label: 'Rides a week',
                value: ridesPerWeek(
                  rides,
                  DateTime.now().toUtc(),
                ).toStringAsFixed(1),
                size: MetricSize.small,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.section),
          const SectionHeader(title: 'Personal bests'),
          DividedColumn(
            children: [
              _Best(
                label: 'Longest ride',
                value: '${Fmt.km(longest.distanceM)} km',
                sub: longest.title,
              ),
              _Best(
                label: 'Fastest average',
                value: '${Fmt.kmh(fastest.avgSpeedMps)} km/h',
                sub: fastest.title,
              ),
              _Best(
                label: 'Most climbing',
                value: '${mostClimb.elevationGainM.round()} m',
                sub: mostClimb.title,
              ),
            ],
          ),
        ],
      ),
    );
  }

  static List<String> _lastMonths(int n) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final now = DateTime.now();
    return [for (var i = n - 1; i >= 0; i--) names[(now.month - 1 - i) % 12]];
  }
}

class _Best extends StatelessWidget {
  const _Best({required this.label, required this.value, required this.sub});
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(label),
    subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: Text(value, style: AppTypography.metricM),
  );
}
