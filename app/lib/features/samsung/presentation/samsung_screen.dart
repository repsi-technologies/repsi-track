import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../imports/presentation/import_ride_button.dart';
import '../../watch/application/watch_providers.dart';
import '../../watch/domain/watch_heart_rate.dart';

/// Samsung Health in REPSI (ADR-029): rides as GPX files, heart rate through
/// the phone's health store. Says plainly what isn't automatic.
class SamsungScreen extends ConsumerWidget {
  const SamsungScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final link = ref.watch(watchLinkProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Samsung Health')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          Text('SAMSUNG HEALTH', style: t.displaySmall),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Bring rides and heart rate from your Galaxy Watch or Samsung phone into REPSI.',
            style: t.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xxl),
          const SectionHeader(title: 'Import a ride file'),
          Text(
            'In Samsung Health, open the ride, look for "Export as GPX" in its menu or at the bottom, and save the file. Then pick it here. It becomes a ride like any other, with your hidden start and finish. The menu differs between versions of Samsung Health.',
            style: t.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          const ImportRideButton(label: 'Import GPX file'),
          const SizedBox(height: AppSpacing.section),
          const SectionHeader(title: 'Heart rate'),
          ..._heartRate(t, link, ref.read(watchLinkProvider.notifier)),
          const SizedBox(height: AppSpacing.section),
          const SectionHeader(title: 'Automatic rides?'),
          Text(
            'Not yet. Samsung has to approve REPSI before the app can read rides with their route from Samsung Health. Nothing is live from the watch either: for live links and the group map, record with REPSI on the phone.',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }

  List<Widget> _heartRate(
    TextTheme t,
    WatchLink? link,
    WatchLinkNotifier notifier,
  ) => switch (link) {
    WatchLink.connected => const [
      InfoRow(
        icon: Icons.favorite_outline_rounded,
        text: 'REPSI may read heart rate. It shows on a ride\'s summary once Samsung Health has shared it with Health Connect.',
      ),
    ],
    WatchLink.notConnected || WatchLink.needsHealthConnect => [
      Text(
        'In Samsung Health, open Settings, then Health Connect, and allow heart rate. Then allow REPSI to read it. It stays on this phone and is never uploaded.',
        style: t.bodySmall,
      ),
      const SizedBox(height: AppSpacing.lg),
      SecondaryButton(
        label: link == WatchLink.needsHealthConnect
            ? 'Get Health Connect'
            : 'Allow heart rate',
        onPressed: notifier.connect,
      ),
    ],
    _ => [
      Text(
        'Heart rate from your watch works in the REPSI app for Android, through Health Connect.',
        style: t.bodySmall,
      ),
    ],
  };
}
