import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../application/moderation_providers.dart';

class BlockedRidersScreen extends ConsumerWidget {
  const BlockedRidersScreen({super.key});

  Future<void> _unblock(BuildContext context, WidgetRef ref, String id) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(blockedRidersProvider.notifier).unblock(id);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't unblock. Check your connection."),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Blocked riders')),
    body: ref
        .watch(blockedRidersProvider)
        .when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(
            message: "Couldn't load your list",
            onRetry: () => ref.invalidate(blockedRidersProvider),
          ),
          data: (riders) => riders.isEmpty
              ? const EmptyState(
                  title: 'Nobody blocked',
                  message: 'To block a rider, open them from the group map. You two can then no longer be in the same group.',
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  children: [
                    DividedColumn(
                      children: [
                        for (final r in riders)
                          ListTile(
                            title: Text(r.name),
                            trailing: TextButton(
                              onPressed: () => _unblock(context, ref, r.userId),
                              child: const Text('Unblock'),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
        ),
  );
}
