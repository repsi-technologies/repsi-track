enum Experience {
  beginner('Beginner', 'Getting comfortable on two wheels'),
  intermediate('Intermediate', 'Regular rides, 20–60 km'),
  professional('Professional', 'Long distance, training plans');

  const Experience(this.label, this.description);
  final String label;
  final String description;
}

enum BikeType {
  road('Road'),
  mountain('Mountain'),
  hybrid('Hybrid'),
  electric('Electric'),
  other('Other');

  const BikeType(this.label);
  final String label;
}

/// The signed-in rider's own profile (row in `public.profiles`).
class Profile {
  const Profile({
    required this.id,
    required this.displayName,
    this.experience,
    this.bikeType,
    this.weightKg,
    this.discoveryEnabled = false,
    this.autoJoinNearby = false,
    this.sharePopular = false,
    this.privacyZoneM = 300,
    this.onboardedAt,
  });

  final String id;
  final String displayName;
  final Experience? experience;
  final BikeType? bikeType;
  final double? weightKg;
  final bool discoveryEnabled;

  /// Joins a nearby group on the same route without a prompt (ADR-015).
  /// Only possible while [discoveryEnabled].
  final bool autoJoinNearby;

  /// Adds this rider's finished rides, without their hidden start and
  /// finish, to the anonymous popular-routes layer (ADR-027). Off by default.
  final bool sharePopular;
  final int privacyZoneM;
  final DateTime? onboardedAt;

  bool get isOnboarded => onboardedAt != null;

  factory Profile.fromRow(Map<String, dynamic> r) => Profile(
    id: r['id'] as String,
    displayName: r['display_name'] as String,
    experience: _enumByName(Experience.values, r['experience'] as String?),
    bikeType: _enumByName(BikeType.values, r['bike_type'] as String?),
    weightKg: (r['weight_kg'] as num?)?.toDouble(),
    discoveryEnabled: r['discovery_enabled'] as bool? ?? false,
    autoJoinNearby: r['auto_join_nearby'] as bool? ?? false,
    sharePopular: r['share_popular'] as bool? ?? false,
    privacyZoneM: r['privacy_zone_m'] as int? ?? 300,
    onboardedAt: r['onboarded_at'] == null
        ? null
        : DateTime.parse(r['onboarded_at'] as String),
  );

  static T? _enumByName<T extends Enum>(List<T> values, String? name) {
    if (name == null) return null;
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}
