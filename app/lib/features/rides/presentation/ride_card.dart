import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/route_sketch.dart';
import '../domain/ride_models.dart';
import 'ride_name_sheet.dart';

/// One ride in a list: what, when, three key numbers and the route shape.
class RideCard extends ConsumerWidget {
  const RideCard({super.key, required this.ride});
  final RideRecord ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final group = ride.groupName == null ? '' : ', ${ride.groupSize} riders';
    return InkWell(
      onTap: () => context.push(Routes.rideSummary(ride.id)),
      // Hold to name or rename without opening the ride.
      onLongPress: () => renameRide(context, ref, ride),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Row(
          children: [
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
                    '${Fmt.date(ride.startedAt)}, ${Fmt.time(ride.startedAt)}$group',
                    style: t.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (!ride.hasDistance)
                    Text('No distance recorded', style: t.bodyMedium)
                  else
                    Wrap(
                      spacing: AppSpacing.xl,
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
            const SizedBox(width: AppSpacing.lg),
            RouteSketch(route: ride.route),
          ],
        ),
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
      text: value,
      style: AppTypography.metricM.copyWith(fontSize: 30),
      children: [
        if (unit != null)
          TextSpan(
            text: ' $unit',
            style: const TextStyle(
              fontSize: 18,
              color: AppColors.textSecondary,
            ),
          ),
      ],
    ),
  );
}
