import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/map/offline_map_store.dart';
import '../../../core/theme/app_theme.dart';
import '../application/offline_maps.dart';
import '../domain/journey.dart';

/// Saves the map along a journey on this phone, or removes it.
class OfflineMapTile extends ConsumerWidget {
  const OfflineMapTile({super.key, required this.journey});
  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(offlineMapStoreProvider).supported ||
        journey.route.length < 2) {
      return const SizedBox.shrink();
    }
    final saved = ref.watch(offlineMapProvider(journey.id)).value;
    final progress = ref.watch(offlineDownloadsProvider)[journey.id];
    final downloads = ref.read(offlineDownloadsProvider.notifier);

    Future<void> save() async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await downloads.save(journey);
      } catch (_) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'The map isn\'t complete. Try again with internet: it goes on where it stopped.',
            ),
          ),
        );
      }
    }

    if (progress != null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(
            value: progress,
            strokeWidth: 3,
            color: AppColors.text,
            backgroundColor: AppColors.surfaceHigh,
          ),
        ),
        title: Text('Saving the map: ${(progress * 100).floor()}%'),
        subtitle: const Text('Keep the app open until it\'s done'),
      );
    }
    if (saved != null) {
      final mb = (saved.bytes / (1024 * 1024)).ceil();
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.download_done_rounded),
        title: const Text('Map saved on this phone'),
        subtitle: Text(
          saved.maxZoom >= 13
              ? '$mb MB, about 1 km either side of the route'
              : '$mb MB, main roads only: the route is very long',
        ),
        trailing: IconButton(
          tooltip: 'Remove the saved map',
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: () => downloads.delete(journey.id),
        ),
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.download_rounded),
      title: const Text('Save the map for offline'),
      subtitle: const Text('Up to 50 MB. Use Wi-Fi if you can.'),
      onTap: save,
    );
  }
}
