import '../../../core/models/geo_point.dart';

enum MemberStatus {
  active('Riding'),
  paused('Paused'),
  offline('Offline'),
  finished('Finished'),

  /// In the group, but not on a ride.
  idle('Not riding');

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

  /// Opens the app on the join screen, or a page with the code. The code sits
  /// after the #, the part browsers never send to a web server.
  String get inviteUrl => 'https://track.repsi.app/g/#$inviteCode';

  String get inviteText =>
      'Ride with me on REPSI TRACK. Join "$name": $inviteUrl\n'
      'Or enter the code $inviteCode under Groups.';
}

/// The code in an invite link: `https://track.repsi.app/g/#CODE`, or
/// `app.repsi.track://join/CODE` from the page behind it. Null for any other
/// link.
String? inviteCodeFrom(Uri link) {
  final code = switch (link) {
    Uri(scheme: 'https', host: 'track.repsi.app', path: '/g' || '/g/') =>
      link.fragment,
    Uri(scheme: 'app.repsi.track', host: 'join', pathSegments: [final code]) =>
      code,
    _ => '',
  }.toUpperCase();
  return RegExp(r'^[0-9A-Z]{8}$').hasMatch(code) ? code : null;
}

/// A member as shown on the group map.
class GroupMember {
  const GroupMember({
    required this.userId,
    required this.name,
    required this.status,
    required this.isLeader,
    required this.lastSeen,
    this.isMe = false,
    this.stamp,
    this.hidden = false,
    this.lastFixAt,
    this.position,
    this.headingDeg,
    this.speedMps,
    this.rideDistanceM,
  });

  /// Longest silence before a member counts as offline. The live page uses
  /// the same limit; a phone with signal is never quiet for more than 30 s.
  static const silentAfter = Duration(seconds: 60);

  /// A rider who stands still sends no new points.
  static const stillAfter = Duration(seconds: 60);

  /// How long the last place of a silent member stays on the map.
  static const placeKept = Duration(hours: 2);

  /// A member silent for this long is no longer out on a ride.
  static const rideForgotten = Duration(hours: 12);

  final String userId;
  final String name;
  final MemberStatus status;
  final bool isLeader;

  /// Last sign of life from the member's phone, on this phone's clock.
  final DateTime lastSeen;
  final bool isMe;

  /// [lastSeen] on the server's clock: tells old news from new.
  final DateTime? stamp;

  /// Close to where they started, so the server keeps the place to itself.
  final bool hidden;

  /// When their newest GPS point was recorded, on this phone's clock.
  final DateTime? lastFixAt;
  final GeoPoint? position;
  final double? headingDeg;
  final double? speedMps;
  final double? rideDistanceM;

  bool get isOnline =>
      status == MemberStatus.active || status == MemberStatus.paused;

  bool standsStill(DateTime now) =>
      status == MemberStatus.active &&
      lastFixAt != null &&
      now.difference(lastFixAt!) > stillAfter;

  /// This member after [now]: silence turns a rider offline, later takes the
  /// place off the map, and never takes them out of the group.
  GroupMember at(DateTime now) {
    final silent = now.difference(lastSeen);
    if (silent > rideForgotten && status != MemberStatus.idle) {
      return _as(MemberStatus.idle, keepPlace: false);
    }
    if (isOnline && silent > silentAfter) {
      return _as(MemberStatus.offline, keepPlace: silent <= placeKept);
    }
    return this;
  }

  GroupMember _as(MemberStatus status, {required bool keepPlace}) =>
      GroupMember(
        userId: userId,
        name: name,
        status: status,
        isLeader: isLeader,
        lastSeen: lastSeen,
        isMe: isMe,
        stamp: stamp,
        hidden: hidden && keepPlace,
        lastFixAt: lastFixAt,
        position: keepPlace ? position : null,
        headingDeg: keepPlace ? headingDeg : null,
        rideDistanceM: rideDistanceM,
      );

  /// Newer news about the same member; a position message carries no name.
  GroupMember updatedBy(GroupMember news) => GroupMember(
    userId: userId,
    name: name,
    status: news.status,
    isLeader: isLeader,
    lastSeen: news.lastSeen,
    isMe: isMe,
    stamp: news.stamp,
    hidden: news.hidden,
    lastFixAt: news.lastFixAt,
    position: news.position,
    headingDeg: news.headingDeg,
    speedMps: news.speedMps,
    rideDistanceM: news.rideDistanceM,
  );

  bool newerThan(GroupMember other) =>
      stamp != null && other.stamp != null && stamp!.isAfter(other.stamp!);
}

/// Everyone in a group, as the server knows them now.
class GroupSnapshot {
  const GroupSnapshot({required this.topic, required this.members});

  /// Channel with what happens next. It gets a new name when someone leaves,
  /// so that former members can't keep listening (ADR-021).
  final String topic;
  final List<GroupMember> members;
}

/// Something that happened in a group since the snapshot.
sealed class GroupNews {
  const GroupNews();
}

/// The channel is open, or was lost and is being reopened.
class GroupListening extends GroupNews {
  const GroupListening(this.on);
  final bool on;
}

/// A member moved, paused or resumed. Has no name: see
/// [GroupMember.updatedBy].
class GroupMoved extends GroupNews {
  const GroupMoved(this.member);
  final GroupMember member;
}

/// Someone joined, left or finished: time for a new snapshot.
class GroupChanged extends GroupNews {
  const GroupChanged();
}

abstract interface class GroupLiveApi {
  /// Null when the rider isn't a member (any more), or the group closed.
  Future<GroupSnapshot?> snapshot(String groupId);

  /// Listens until the subscription is cancelled.
  Stream<GroupNews> listen(String topic);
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
