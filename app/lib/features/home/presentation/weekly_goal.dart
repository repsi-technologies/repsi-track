import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs/ride_prefs.dart';
import '../../../core/theme/app_theme.dart';

/// This week's kilometres against the rider's own goal.
class WeeklyGoal extends ConsumerWidget {
  const WeeklyGoal({super.key, required this.km});
  final double km;

  static const _choices = [10, 25, 50, 75, 100, 150, 200];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final goal = ref.watch(ridePrefsProvider).weeklyGoalKm;
    if (goal == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => _choose(context, ref, goal),
          child: const Text('Set a weekly goal'),
        ),
      );
    }
    final left = goal - km;
    return InkWell(
      onTap: () => _choose(context, ref, goal),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Weekly goal: $goal km', style: t.titleSmall),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  left <= 0 ? 'Reached' : '${left.toStringAsFixed(1)} km to go',
                  style: t.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            LinearProgressIndicator(
              value: (km / goal).clamp(0.0, 1.0),
              minHeight: 8,
              color: AppColors.text,
              backgroundColor: AppColors.surfaceHigh,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _choose(BuildContext context, WidgetRef ref, int? goal) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) {
          void pick(int? km) {
            final prefs = ref.read(ridePrefsProvider);
            ref
                .read(ridePrefsProvider.notifier)
                .set(prefs.copyWith(weeklyGoalKm: () => km));
            Navigator.of(ctx).pop();
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xxl,
              0,
              AppSpacing.xxl,
              AppSpacing.xxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Kilometres a week',
                  style: Theme.of(ctx).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.xl),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in _choices)
                      ChoiceChip(
                        label: Text('$c km'),
                        selected: c == goal,
                        onSelected: (_) => pick(c),
                      ),
                  ],
                ),
                if (goal != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  TextButton(
                    onPressed: () => pick(null),
                    child: const Text('Remove goal'),
                  ),
                ],
              ],
            ),
          );
        },
      );
}
