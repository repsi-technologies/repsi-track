import '../../../core/models/geo_point.dart';

enum MemberStatus {
  active('Riding'),
  paused('Paused'),
  offline('Offline'),
  finished('Finished'),
  left('Left');

  const MemberStatus(this.label);
  final String label;

  static MemberStatus parse(String s) =>
      MemberStatus.values.firstWhere((v) => v.name == s, orElse: () => offline);
}

/// A group the signed-in rider belongs to.
class RideGroup {
  const RideGroup({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.isLeader,
    required this.isActive,
    this.memberCount,
  });

  final String id;
  final String name;
  final String inviteCode;
  final bool isLeader;
  final bool isActive;
  final int? memberCount;

  String get inviteUrl => 'https://track.repsi.app/g/$inviteCode';
}

/// A member as shown on the live group screen.
class GroupMember {
  const GroupMember({
    required this.userId,
    required this.name,
    required this.status,
    required this.isLeader,
    required this.lastSeen,
    this.position,
    this.speedMps,
    this.distanceFromLeaderM,
    this.rideDistanceM,
  });

  final String userId;
  final String name;
  final MemberStatus status;
  final bool isLeader;
  final DateTime lastSeen;
  final GeoPoint? position;
  final double? speedMps;
  final double? distanceFromLeaderM;
  final double? rideDistanceM;

  bool get isOnline =>
      status == MemberStatus.active || status == MemberStatus.paused;
}

enum RelativeDirection { ahead, behind, alongside }

/// A nearby opted-in rider. Coarse info only (no coordinates) — see doc 05.
class NearbyRider {
  const NearbyRider({
    required this.firstName,
    required this.distanceBucket,
    required this.direction,
    required this.sameHeading,
    required this.speedKmh,
  });

  final String firstName;
  final String distanceBucket; // "<100 m", "~200 m", "~300 m"
  final RelativeDirection direction;
  final bool sameHeading;
  final int speedKmh;
}

/// A discovery suggestion pushed by the server.
class GroupSuggestion {
  const GroupSuggestion({
    required this.id,
    required this.riders,
    required this.routeHint,
    required this.expiresAt,
    this.existingGroupName,
  });

  final String id;
  final List<NearbyRider> riders;
  final String routeHint;
  final DateTime expiresAt;
  final String? existingGroupName;
}

/// The group a rider was just put in by opt-in auto-join (ADR-015).
class AutoJoined {
  const AutoJoined({required this.groupId, required this.groupName});

  final String groupId;
  final String groupName;
}
