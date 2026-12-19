import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../groups/application/groups_providers.dart';
import '../data/moderation_repository.dart';
import '../domain/moderation.dart';

final moderationRepositoryProvider = Provider<ModerationRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : ModerationRepository(client);
});

/// Riders I blocked, newest first.
class BlockedRidersNotifier extends AsyncNotifier<List<BlockedRider>> {
  @override
  Future<List<BlockedRider>> build() async {
    ref.watch(currentUserIdProvider); // Another rider has another list.
    return await ref.watch(moderationRepositoryProvider)?.blocked() ?? const [];
  }

  Future<void> block(String userId) async {
    await ref.read(moderationRepositoryProvider)!.block(userId);
    ref.invalidateSelf();
    ref.invalidate(myGroupsProvider); // A block ends the shared groups.
  }

  Future<void> unblock(String userId) async {
    await ref.read(moderationRepositoryProvider)!.unblock(userId);
    ref.invalidateSelf();
  }
}

final blockedRidersProvider =
    AsyncNotifierProvider<BlockedRidersNotifier, List<BlockedRider>>(
      BlockedRidersNotifier.new,
    );
