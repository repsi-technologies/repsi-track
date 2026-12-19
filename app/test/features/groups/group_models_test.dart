import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/features/groups/application/group_live_controller.dart';
import 'package:repsi_track/features/groups/data/supabase_group_live_api.dart';
import 'package:repsi_track/features/groups/domain/group_models.dart';
import 'package:repsi_track/features/groups/presentation/member_words.dart';

void main() {
  final now = DateTime.utc(2026, 12, 19, 8);

  GroupMember rider(
    String name, {
    MemberStatus status = MemberStatus.active,
    Duration silent = Duration.zero,
    Duration still = Duration.zero,
    GeoPoint? at = const GeoPoint(12.97, 77.59),
    bool leader = false,
    bool me = false,
    bool hidden = false,
  }) => GroupMember(
    userId: name,
    name: name,
    status: status,
    isLeader: leader,
    isMe: me,
    lastSeen: now.subtract(silent),
    lastFixAt: now.subtract(still),
    position: at,
    speedMps: 6,
    hidden: hidden,
  );

  group('silence', () {
    test('a minute without a word is still fine', () {
      final m = rider('Ben', silent: const Duration(seconds: 60)).at(now);
      expect(m.status, MemberStatus.active);
    });

    test('longer makes a rider offline, at their last place', () {
      for (final status in [MemberStatus.active, MemberStatus.paused]) {
        final m = rider(
          'Ben',
          status: status,
          silent: const Duration(seconds: 61),
        ).at(now);
        expect(m.status, MemberStatus.offline);
        expect(m.position, isNotNull);
        expect(m.speedMps, isNull, reason: 'nobody knows how fast now');
      }
    });

    test('the place goes after two hours, the member never does', () {
      final m = rider('Ben', silent: const Duration(hours: 2, minutes: 1));
      expect(m.at(now).status, MemberStatus.offline);
      expect(m.at(now).position, isNull);
      final next = rider('Ben', silent: const Duration(hours: 13)).at(now);
      expect(next.status, MemberStatus.idle);
    });

    test('a finished ride is not an offline one', () {
      final m = rider(
        'Ben',
        status: MemberStatus.finished,
        silent: const Duration(hours: 1),
      ).at(now);
      expect(m.status, MemberStatus.finished);
    });
  });

  group('words', () {
    final me = rider('Asha', me: true);

    test('say how far away someone is', () {
      final ben = rider('Ben', leader: true, at: const GeoPoint(12.973, 77.59));
      expect(memberLine(ben, me: me, now: now), 'Leader, riding, 334 m away');
      expect(memberLine(ben, now: now), 'Leader, riding');
      expect(memberLine(me, me: me, now: now), 'Riding');
    });

    test('tell standing still, hidden and offline apart', () {
      expect(
        memberLine(rider('Ben', still: const Duration(minutes: 3)), now: now),
        'Standing still',
      );
      expect(
        memberLine(rider('Ben', hidden: true, at: null), me: me, now: now),
        'Riding, place hidden near their start',
      );
      expect(
        memberLine(
          rider('Ben', silent: const Duration(minutes: 4)).at(now),
          now: now,
        ),
        'Offline, seen 4 min ago',
      );
    });
  });

  test('nearest rider first, then offline, then who is not riding', () {
    final list = sortMembers([
      rider('Zed', status: MemberStatus.idle, at: null),
      rider('Off', status: MemberStatus.offline),
      rider('Far', at: const GeoPoint(12.99, 77.59)),
      rider('Near', at: const GeoPoint(12.971, 77.59)),
      rider('Hidden', at: null, hidden: true),
      rider('Me', me: true),
    ], const GeoPoint(12.97, 77.59));
    expect(
      [for (final m in list) m.name],
      ['Me', 'Near', 'Far', 'Hidden', 'Off', 'Zed'],
    );
  });

  group('server messages', () {
    test('times move to this phone\'s clock', () {
      // This phone runs 5 minutes ahead of the server.
      final m = SupabaseGroupLiveApi.parseMember({
        'user_id': 'b',
        'status': 'active',
        'hidden': false,
        'now': '2026-12-19T07:55:00+00:00',
        'seen': '2026-12-19T07:54:50+00:00',
        't': '2026-12-19T07:54:48+00:00',
        'lat': 12.98,
        'lng': 77,
        'spd': 5.5,
        'dist': 1112,
      }, now);
      expect(now.difference(m.lastSeen), const Duration(seconds: 10));
      expect(now.difference(m.lastFixAt!), const Duration(seconds: 12));
      expect(m.position, const GeoPoint(12.98, 77));
      expect(m.rideDistanceM, 1112);
      expect(m.at(now).status, MemberStatus.active);
    });

    test('a hidden rider has no place', () {
      final m = SupabaseGroupLiveApi.parseMember({
        'user_id': 'b',
        'status': 'active',
        'hidden': true,
        'now': '2026-12-19T08:00:00Z',
        'seen': '2026-12-19T08:00:00Z',
        't': null,
      }, now);
      expect(m.hidden, isTrue);
      expect(m.position, isNull);
    });
  });

  group('invite links', () {
    test('open with a code, from the link or the page behind it', () {
      for (final link in [
        'https://track.repsi.app/g/#7K2M9QXP',
        'https://track.repsi.app/g#7k2m9qxp',
        'app.repsi.track://join/7K2M9QXP',
      ]) {
        expect(inviteCodeFrom(Uri.parse(link)), '7K2M9QXP', reason: link);
      }
    });

    test('other links are left alone', () {
      for (final link in [
        'app.repsi.track://login-callback?code=7K2M9QXP',
        'https://track.repsi.app/live/#7K2M9QXP',
        'https://evil.example/g/#7K2M9QXP',
        'https://track.repsi.app/g/',
        'https://track.repsi.app/g/#../home',
        'app.repsi.track://join/7K2M9QXP/more',
      ]) {
        expect(inviteCodeFrom(Uri.parse(link)), isNull, reason: link);
      }
    });

    test('the group makes the link it reads', () {
      const g = RideGroup(
        id: 'g',
        name: 'Sunday',
        inviteCode: '7K2M9QXP',
        isLeader: true,
        isActive: true,
      );
      expect(inviteCodeFrom(Uri.parse(g.inviteUrl)), g.inviteCode);
      expect(g.inviteText, contains(g.inviteUrl));
    });
  });
}
