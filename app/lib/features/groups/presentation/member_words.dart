import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../application/group_live_controller.dart';
import '../domain/group_models.dart';

/// How a member is doing, in one line: "Leader, riding, 350 m away".
String memberLine(GroupMember m, {GroupMember? me, required DateTime now}) {
  final away = m.isMe ? null : metresBetween(me?.position, m.position);
  final parts = [
    if (m.isLeader) 'Leader',
    if (m.standsStill(now)) 'Standing still' else m.status.label,
    if (m.hidden && m.isOnline) 'place hidden near their start',
    if (away != null) '${Fmt.metres(away)} away',
    if (m.status == MemberStatus.offline)
      'seen ${Fmt.ago(now.difference(m.lastSeen))}',
  ];
  return [
    parts.first,
    for (final p in parts.skip(1)) p[0].toLowerCase() + p.substring(1),
  ].join(', ');
}

/// Orange only for who is live.
Color memberColor(GroupMember m) => switch (m.status) {
  MemberStatus.active => AppColors.flame,
  MemberStatus.paused => AppColors.warning,
  _ => AppColors.textMuted,
};

const groupSharingNote =
    'While you ride, your groups see where you are, except close to where you started. You can leave a group at any time.';
