import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/states.dart';
import '../application/rides_providers.dart';
import '../domain/ride_models.dart';
import 'ride_card.dart';

enum _Filter { all, solo, group }

final _filterProvider = NotifierProvider<_FilterNotifier, _Filter>(
  _FilterNotifier.new,
);

class _FilterNotifier extends Notifier<_Filter> {
  @override
  _Filter build() => _Filter.all;
  void set(_Filter f) => state = f;
}

class RideHistoryScreen extends ConsumerWidget {
  const RideHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rides = ref.watch(rideHistoryProvider);
    final filter = ref.watch(_filterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rides'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Analytics',
            icon: const Icon(Icons.insights_rounded),
            onPressed: () => context.push(Routes.analytics),
          ),
        ],
      ),
      body: rides.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorState(
          message: 'Couldn\'t load rides',
          onRetry: () => ref.invalidate(rideHistoryProvider),
        ),
        data: (all) {
          if (all.isEmpty) {
            return EmptyState(
              photo: RidePhotos.fog,
              icon: Icons.route_outlined,
              title: 'No rides yet',
              message: 'Your rides appear here with route, speed and climbing — even ones recorded offline.',
              actionLabel: 'Start a ride',
              onAction: () => context.push(Routes.startRide),
            );
          }
          final list = switch (filter) {
            _Filter.all => all,
            _Filter.solo => all.where((r) => r.groupName == null).toList(),
            _Filter.group => all.where((r) => r.groupName != null).toList(),
          };
          final totalKm = all.fold<double>(0, (a, r) => a + r.distanceM) / 1000;
          final totalTime = all.fold<Duration>(
            Duration.zero,
            (a, r) => a + r.movingTime,
          );
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(rideHistoryProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                AppSpacing.xxxl,
              ),
              children: [
                RepsiCard(
                  child: MetricRow(
                    children: [
                      MetricTile(
                        label: 'Total',
                        value: totalKm.toStringAsFixed(0),
                        unit: 'km',
                        size: MetricSize.small,
                      ),
                      MetricTile(
                        label: 'Rides',
                        value: '${all.length}',
                        size: MetricSize.small,
                      ),
                      MetricTile(
                        label: 'Time',
                        value: Fmt.durationShort(totalTime),
                        size: MetricSize.small,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                SegmentedButton<_Filter>(
                  segments: const [
                    ButtonSegment(value: _Filter.all, label: Text('All')),
                    ButtonSegment(value: _Filter.solo, label: Text('Solo')),
                    ButtonSegment(value: _Filter.group, label: Text('Group')),
                  ],
                  selected: {filter},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) =>
                      ref.read(_filterProvider.notifier).set(s.first),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.xxl),
                    child: Text(
                      'No ${filter.name} rides yet.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ..._grouped(context, list),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _grouped(BuildContext context, List<RideRecord> list) {
    final out = <Widget>[];
    String? lastHeader;
    var i = 0;
    for (final r in list) {
      final days = DateTime.now().toUtc().difference(r.startedAt).inDays;
      final header = days < 7
          ? 'THIS WEEK'
          : days < 14
          ? 'LAST WEEK'
          : 'EARLIER';
      if (header != lastHeader) {
        out.add(
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.sm,
            ),
            child: Text(header, style: AppTypography.overline),
          ),
        );
        lastHeader = header;
      }
      out.add(
        FadeSlideIn(
          delay: Duration(milliseconds: 40 * i++),
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: RideCard(ride: r),
          ),
        ),
      );
    }
    return out;
  }
}
