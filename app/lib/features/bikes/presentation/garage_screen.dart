import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../application/bikes_providers.dart';
import '../domain/bike.dart';
import 'bike_art.dart';

/// The rider's bikes, the default first, with the distance ridden on each.
class GarageScreen extends ConsumerStatefulWidget {
  const GarageScreen({super.key});

  @override
  ConsumerState<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends ConsumerState<GarageScreen> {
  @override
  void initState() {
    super.initState();
    // Bikes added on another phone.
    Future.microtask(() => ref.read(bikeControllerProvider).sync());
  }

  @override
  Widget build(BuildContext context) {
    final bikes = ref.watch(bikesProvider);
    final km = ref.watch(metresPerBikeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Your bikes')),
      floatingActionButton: (bikes.value?.isEmpty ?? true)
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push(Routes.bikeNew),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add bike'),
            ),
      body: bikes.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorState(
          message: 'Couldn\'t load your bikes',
          onRetry: () => ref.invalidate(bikesProvider),
        ),
        data: (list) => list.isEmpty
            ? EmptyState(
                title: 'No bikes yet',
                message: 'Add your bike and every ride knows what you rode, with the kilometres on each.',
                actionLabel: 'Add bike',
                onAction: () => context.push(Routes.bikeNew),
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
                    children: [
                      for (final b in list)
                        _BikeRow(bike: b, metres: km[b.id] ?? 0),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _BikeRow extends ConsumerWidget {
  const _BikeRow({required this.bike, required this.metres});
  final Bike bike;
  final double metres;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final due = ref.watch(bikeDueProvider(bike.id));
    return InkWell(
      onTap: () => context.push(Routes.bikeEdit(bike.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Row(
          children: [
            BikePicture(bike: bike, width: 112),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bike.name,
                    style: t.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    bike.detail,
                    style: t.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text.rich(
                    TextSpan(
                      text: Fmt.km(metres),
                      style: AppTypography.metricM.copyWith(fontSize: 26),
                      children: [TextSpan(text: ' km', style: t.bodySmall)],
                    ),
                  ),
                  if (due != null)
                    InkWell(
                      onTap: () => context.push(Routes.bikeService(bike.id)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          due,
                          style: t.bodySmall?.copyWith(
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (bike.isDefault)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.sm),
                child: Text('Default', style: t.labelMedium),
              )
            else
              IconButton(
                tooltip: 'Make default',
                icon: const Icon(Icons.star_border_rounded),
                onPressed: () =>
                    ref.read(bikeControllerProvider).setDefault(bike.id),
              ),
          ],
        ),
      ),
    );
  }
}

/// Picks the bike for a ride. Returns the chosen id, `''` for "no bike",
/// or null when closed.
Future<String?> showBikePicker(
  BuildContext context, {
  required List<Bike> bikes,
  String? selected,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * 0.8,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xxl,
          0,
          AppSpacing.xxl,
          AppSpacing.xxl,
        ),
        children: [
          Text('Which bike?', style: Theme.of(ctx).textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.md),
          for (final b in bikes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: BikePicture(bike: b, width: 64),
              title: Text(b.name),
              subtitle: Text(b.detail),
              trailing: b.id == selected
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.of(ctx).pop(b.id),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const SizedBox(
              width: 64,
              child: Icon(Icons.block_rounded, color: AppColors.textMuted),
            ),
            title: const Text('No bike'),
            trailing: selected == null ? const Icon(Icons.check_rounded) : null,
            onTap: () => Navigator.of(ctx).pop(''),
          ),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(
            label: 'Add a bike',
            onPressed: () {
              Navigator.of(ctx).pop();
              ctx.push(Routes.bikeNew);
            },
          ),
        ],
      ),
    ),
  ),
);
