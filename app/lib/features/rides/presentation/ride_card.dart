import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/route_sketch.dart';
import '../domain/ride_models.dart';

/// One ride in a list: route thumbnail, title, date and three key stats.
class RideCard extends StatelessWidget {
  const RideCard({super.key, required this.ride});
  final RideRecord ride;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RepsiCard(
      onTap: () => context.push(Routes.rideSummary(ride.id)),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          RouteSketch(route: ride.route),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ride.title,
                  style: t.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${Fmt.date(ride.startedAt)} · ${Fmt.time(ride.startedAt)}${ride.groupName != null ? ' · ${ride.groupSize} riders' : ''}',
                  style: t.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: 2,
                  children: [
                    _Stat(value: Fmt.km(ride.distanceM), unit: 'km'),
                    _Stat(value: Fmt.durationShort(ride.movingTime)),
                    _Stat(value: Fmt.kmh(ride.avgSpeedMps), unit: 'km/h'),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, this.unit});
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: value,
          style: AppTypography.metricM.copyWith(fontSize: 16),
        ),
        if (unit != null)
          TextSpan(
            text: ' $unit',
            style: Theme.of(context).textTheme.labelSmall,
          ),
      ],
    ),
  );
}
