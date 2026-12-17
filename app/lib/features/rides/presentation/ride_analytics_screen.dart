import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/states.dart';
import '../application/rides_providers.dart';

class RideAnalyticsScreen extends ConsumerWidget {
  const RideAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final week = ref.watch(weeklyStatsProvider);
    final months = ref.watch(monthlyKmProvider);
    final rides = ref.watch(rideHistoryProvider).value ?? const [];

    if (week == null || rides.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Analytics')),
        body: const EmptyState(
          icon: Icons.insights_rounded,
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
    final avgSpeed =
        rides.fold<double>(0, (a, r) => a + r.avgSpeedMps) / rides.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: staggered([
          const SectionHeader(title: 'This week'),
          GradientCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${week.totalKm.toStringAsFixed(1)} km',
                  style: AppTypography.metricL.copyWith(color: Colors.white),
                ),
                Text(
                  '${week.rides} rides · ${Fmt.durationShort(week.movingTime)} · ${week.elevationM.round()} m climbed',
                  style: t.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          RepsiCard(
            child: BarChart(
              values: week.dayKm,
              labels: week.dayLabels,
              highlightIndex: DateTime.now().weekday - 1,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          const SectionHeader(title: 'Last 6 months'),
          RepsiCard(
            child: BarChart(
              values: months,
              labels: _lastMonths(months.length),
              highlightIndex: months.length - 1,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          const SectionHeader(title: 'Averages'),
          RepsiCard(
            child: MetricRow(
              children: [
                MetricTile(
                  label: 'Avg speed',
                  value: Fmt.kmh(avgSpeed),
                  unit: 'km/h',
                  size: MetricSize.small,
                ),
                MetricTile(
                  label: 'Avg ride',
                  value: Fmt.km(
                    rides.fold<double>(0, (a, r) => a + r.distanceM) /
                        rides.length,
                  ),
                  unit: 'km',
                  size: MetricSize.small,
                ),
                MetricTile(
                  label: 'Rides / wk',
                  value: (rides.length / 2).toStringAsFixed(1),
                  size: MetricSize.small,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          const SectionHeader(title: 'Personal bests'),
          _Best(
            icon: Icons.straighten_rounded,
            label: 'Longest ride',
            value: '${Fmt.km(longest.distanceM)} km',
            sub: longest.title,
          ),
          const SizedBox(height: AppSpacing.sm),
          _Best(
            icon: Icons.speed_rounded,
            label: 'Fastest average',
            value: '${Fmt.kmh(fastest.avgSpeedMps)} km/h',
            sub: fastest.title,
          ),
          const SizedBox(height: AppSpacing.sm),
          _Best(
            icon: Icons.terrain_rounded,
            label: 'Most climbing',
            value: '${mostClimb.elevationGainM.round()} m',
            sub: mostClimb.title,
          ),
          const SizedBox(height: AppSpacing.xxl),
        ]),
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
  const _Best({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
  });
  final IconData icon;
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RepsiCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.flameSoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
            ),
            child: Icon(icon, color: AppColors.flameBright),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.labelMedium),
                Text(
                  sub,
                  style: t.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(value, style: AppTypography.metricM.copyWith(fontSize: 18)),
        ],
      ),
    );
  }
}
