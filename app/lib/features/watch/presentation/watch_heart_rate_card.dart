import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/metrics.dart';
import '../application/watch_providers.dart';
import '../domain/watch_heart_rate.dart';

/// Ride summary: heart rate from the rider's watch (Garmin Connect, …) via
/// Health Connect / Apple Health (ADR-016). Hidden where unsupported.
class WatchHeartRateCard extends ConsumerWidget {
  const WatchHeartRateCard({super.key, required this.from, required this.to});
  final DateTime from;
  final DateTime to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(watchLinkProvider).value;
    if (link == null || link == WatchLink.unsupported) {
      return const SizedBox.shrink();
    }
    final t = Theme.of(context).textTheme;
    final notifier = ref.read(watchLinkProvider.notifier);

    Widget body;
    switch (link) {
      case WatchLink.needsHealthConnect:
        body = _Ask(
          text: 'Garmin Connect, Samsung Health and other watch apps share heart rate through Health Connect. Install it to see your watch\'s heart rate here.',
          action: 'Get Health Connect',
          onTap: notifier.connect,
        );
      case WatchLink.notConnected:
        body = _Ask(
          text: 'Turn on Health Connect sharing in Garmin Connect or Samsung Health, then allow REPSI to read heart rate. It stays on this phone and is never uploaded.',
          action: 'Connect watch data',
          onTap: notifier.connect,
        );
      case WatchLink.connected || WatchLink.unsupported:
        final window = (from: from, to: to);
        final hr = ref.watch(rideHeartRateProvider(window));
        body = hr.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => const SizedBox.shrink(),
          data: (h) => h == null
              ? _Ask(
                  text: 'No heart rate from your watch for this ride yet. Garmin Connect and Samsung Health share it after your watch syncs.',
                  action: 'Check again',
                  onTap: () async =>
                      ref.invalidate(rideHeartRateProvider(window)),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MetricRow(
                      children: [
                        MetricTile(
                          label: 'Average',
                          value: '${h.avgBpm}',
                          unit: 'bpm',
                        ),
                        MetricTile(
                          label: 'Highest',
                          value: '${h.maxBpm}',
                          unit: 'bpm',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text('From ${h.sources.join(', ')}', style: t.bodySmall),
                  ],
                ),
        );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.section),
        const SectionHeader(title: 'Heart rate'),
        body,
      ],
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask({required this.text, required this.action, required this.onTap});
  final String text;
  final String action;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(text, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: AppSpacing.lg),
      OutlinedButton(onPressed: onTap, child: Text(action)),
    ],
  );
}
