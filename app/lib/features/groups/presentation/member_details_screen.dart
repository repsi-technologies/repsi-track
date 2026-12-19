import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status.dart';
import '../../safety/application/moderation_providers.dart';
import '../../safety/presentation/report_sheet.dart';
import '../application/group_live_controller.dart';
import '../domain/group_models.dart';
import 'member_words.dart';

class MemberDetailsScreen extends ConsumerWidget {
  const MemberDetailsScreen({
    super.key,
    required this.groupId,
    required this.memberId,
  });
  final String groupId;
  final String memberId;

  Future<void> _report(BuildContext context, GroupMember m) async {
    final messenger = ScaffoldMessenger.of(context);
    final sent = await showReportSheet(
      context,
      userId: m.userId,
      groupId: groupId,
      name: m.name,
    );
    if (sent) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Report sent. You can also block this rider.'),
        ),
      );
    }
  }

  Future<void> _block(
    BuildContext context,
    WidgetRef ref,
    GroupMember m, {
    required bool leading,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Block ${m.name}?'),
        content: Text(
          '${leading ? 'They are taken out of this group' : 'You leave this group'}, and you two stop seeing each other at once. You can undo it under Settings, Privacy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Block',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(blockedRidersProvider.notifier).block(m.userId);
      messenger.showSnackBar(SnackBar(content: Text('${m.name} is blocked.')));
      if (context.mounted) context.go(Routes.groups);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't block. Check your connection and try again."),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final now = ref.watch(clockProvider)();
    final all = ref.watch(groupMembersProvider(groupId));
    final m = all.where((x) => x.userId == memberId).firstOrNull;
    final me = all.where((x) => x.isMe).firstOrNull;

    if (m == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          title: 'Rider not found',
          message: 'They may have left the group.',
        ),
      );
    }
    final away = m.isMe ? null : metresBetween(me?.position, m.position);
    final moving = m.isOnline && !m.standsStill(now);
    final seen = Fmt.ago(now.difference(m.lastSeen));

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.page,
        ),
        children: [
          Text(m.name, style: t.displaySmall),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              StatusPill(
                label: m.status.label,
                color: memberColor(m),
                icon: Icons.circle,
              ),
              if (m.isLeader) const StatusPill(label: 'Leader'),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (m.position != null) ...[
            SizedBox(
              height: 220,
              child: RepsiMap(
                center: m.position!,
                zoom: 16,
                interactive: false,
                riders: [
                  MapRider(
                    id: m.userId,
                    name: m.name,
                    position: m.position!,
                    online: m.isOnline,
                    isLeader: m.isLeader,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
          ],
          MetricRow(
            children: [
              MetricTile(
                label: 'Speed',
                value: Fmt.kmh(moving ? m.speedMps ?? 0 : 0),
                unit: 'km/h',
                size: MetricSize.small,
              ),
              if (m.rideDistanceM != null)
                MetricTile(
                  label: 'Ridden',
                  value: Fmt.km(m.rideDistanceM!),
                  unit: 'km',
                  size: MetricSize.small,
                ),
              if (away != null)
                MetricTile(
                  label: 'From you',
                  value: Fmt.metres(away),
                  size: MetricSize.small,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (!m.isMe) ...[
            InfoRow(
              icon: m.isOnline
                  ? Icons.wifi_tethering_rounded
                  : m.status == MemberStatus.offline
                  ? Icons.portable_wifi_off_rounded
                  : Icons.pedal_bike_rounded,
              text: switch (m.status) {
                MemberStatus.active || MemberStatus.paused =>
                  m.hidden
                      ? 'Close to where they started, so the exact place is hidden. Last update $seen.'
                      : 'Last update $seen',
                MemberStatus.offline =>
                  'Last seen $seen. They stay in the group, as their phone may just be out of signal.',
                MemberStatus.finished => 'Finished their ride $seen.',
                MemberStatus.idle =>
                  'Their place shows here while they are on a ride.',
              },
            ),
            const SizedBox(height: AppSpacing.xxl),
            SecondaryButton(
              label: 'Report rider',
              onPressed: () => _report(context, m),
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: 'Block rider',
              onPressed: () =>
                  _block(context, ref, m, leading: me?.isLeader ?? false),
            ),
          ],
        ],
      ),
    );
  }
}
