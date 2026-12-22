import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/application/auth_providers.dart';
import '../data/profile_repository.dart';
import '../domain/profile.dart';

final profileRepositoryProvider = Provider<ProfileRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : ProfileRepository(client);
});

/// The signed-in rider's profile; null when signed out.
class MyProfileNotifier extends AsyncNotifier<Profile?> {
  @override
  Future<Profile?> build() async {
    final signedIn = ref.watch(isSignedInProvider);
    final repo = ref.watch(profileRepositoryProvider);
    if (!signedIn || repo == null) return null;
    return repo.fetchMine();
  }

  Future<void> save({
    String? displayName,
    Experience? experience,
    BikeType? bikeType,
    double? weightKg,
    bool clearWeight = false,
    bool? discoveryEnabled,
    bool? autoJoinNearby,
    bool? sharePopular,
    int? privacyZoneM,
    bool markOnboarded = false,
  }) async {
    final repo = ref.read(profileRepositoryProvider);
    if (repo == null) return;
    final updated = await repo.update(
      displayName: displayName,
      experience: experience,
      bikeType: bikeType,
      weightKg: weightKg,
      clearWeight: clearWeight,
      discoveryEnabled: discoveryEnabled,
      autoJoinNearby: autoJoinNearby,
      sharePopular: sharePopular,
      privacyZoneM: privacyZoneM,
      markOnboarded: markOnboarded,
    );
    state = AsyncData(updated);
  }
}

final myProfileProvider = AsyncNotifierProvider<MyProfileNotifier, Profile?>(
  MyProfileNotifier.new,
);
