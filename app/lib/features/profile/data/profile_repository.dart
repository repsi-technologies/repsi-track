import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/profile.dart';

class ProfileRepository {
  ProfileRepository(this._client);
  final SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Not signed in');
    return id;
  }

  /// The row is created by the `on_auth_user_created` trigger at sign-up.
  Future<Profile> fetchMine() async {
    final row = await _client.from('profiles').select().eq('id', _uid).single();
    return Profile.fromRow(row);
  }

  Future<Profile> update({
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
    final changes = <String, dynamic>{
      'display_name': ?displayName?.trim(),
      'experience': ?experience?.name,
      'bike_type': ?bikeType?.name,
      'weight_kg': ?weightKg,
      if (clearWeight) 'weight_kg': null,
      'discovery_enabled': ?discoveryEnabled,
      'auto_join_nearby': ?autoJoinNearby,
      'share_popular': ?sharePopular,
      'privacy_zone_m': ?privacyZoneM,
      if (markOnboarded)
        'onboarded_at': DateTime.now().toUtc().toIso8601String(),
    };
    final row = await _client
        .from('profiles')
        .update(changes)
        .eq('id', _uid)
        .select()
        .single();
    return Profile.fromRow(row);
  }
}
