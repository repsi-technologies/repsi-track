import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/geo_point.dart';
import '../../../core/preview/sample_data.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../rides/application/rides_providers.dart';
import '../application/routes_providers.dart';

/// Where REPSI riders ride most, around the rider's last ride (ADR-027).
/// Anonymous: a cell shows only once 3 different riders went through it.
class PopularRoutesScreen extends ConsumerWidget {
  const PopularRoutesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final rides = ref.watch(rideHistoryProvider).value ?? const [];
    GeoPoint center = SampleData.cubbonPark;
    for (final r in rides) {
      final s = r.route.start;
      if (s != null) {
        center = s;
        break;
      }
    }
    const span = 0.12; // about 13 km each way
    final box = (
      south: ((center.lat - span) * 100).roundToDouble() / 100,
      west: ((center.lng - span) * 100).roundToDouble() / 100,
      north: ((center.lat + span) * 100).roundToDouble() / 100,
      east: ((center.lng + span) * 100).roundToDouble() / 100,
    );
    final cells = ref.watch(popularCellsProvider(box));
    final list = cells.value?.cells ?? const [];
    final most = list.fold<int>(0, (a, c) => math.max(a, c.riders));
    final cellM = (cells.value?.cellDeg ?? 0.003) * 111000;
    return Scaffold(
      appBar: AppBar(title: const Text('Popular routes')),
      body: Column(
        children: [
          Expanded(
            child: RepsiMap(
              center: center,
              zoom: 12,
              heat: [
                for (final c in list)
                  MapHeatCell(
                    c.center,
                    most <= 3 ? 0.5 : (c.riders - 3) / (most - 3),
                  ),
              ],
              heatRadiusM: cellM * 0.7,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (cells.isLoading) const LinearProgressIndicator(),
                if (cells.hasError)
                  const InfoRow(
                    icon: Icons.cloud_off_rounded,
                    text: 'Popular routes need a connection.',
                  )
                else if (!cells.isLoading && list.isEmpty)
                  Text(
                    'Not enough shared rides around here yet. A road shows once 3 riders who share their rides went along it.',
                    style: t.bodyMedium,
                  )
                else if (!cells.isLoading)
                  Text(
                    'Brighter means more riders. Used to pick the most ridden way when you plan a journey.',
                    style: t.bodyMedium,
                  ),
                const SizedBox(height: AppSpacing.md),
                SettingsTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Share your rides here',
                  subtitle: 'Off unless you turn it on, in Privacy',
                  onTap: () => context.push(Routes.privacy),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
