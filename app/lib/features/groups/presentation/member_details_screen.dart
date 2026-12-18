import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status.dart';
import '../application/groups_providers.dart';
import '../domain/group_models.dart';

class MemberDetailsScreen extends ConsumerWidget {
  const MemberDetailsScreen({
    super.key,
    required this.groupId,
    required this.memberId,
  });
  final String groupId;
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final real = groupId == 'preview'
        ? const <GroupMember>[]
        : (ref.watch(groupMembersProvider(groupId)).value ?? const []);
    final all = [...real, ...ref.watch(previewLiveMembersProvider)];
    final m = all.where((x) => x.userId == memberId).firstOrNull;

    if (m == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          title: 'Rider not found',
          message: 'They may have left the group.',
        ),
      );
    }
    final statusColor = switch (m.status) {
      MemberStatus.active => AppColors.flame,
      MemberStatus.paused => AppColors.warning,
      _ => AppColors.textMuted,
    };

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
                color: statusColor,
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
                value: m.speedMps == null ? '0.0' : Fmt.kmh(m.speedMps!),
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
              if (m.distanceFromLeaderM != null)
                MetricTile(
                  label: 'From leader',
                  value: Fmt.metres(m.distanceFromLeaderM!),
                  size: MetricSize.small,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          InfoRow(
            icon: m.isOnline
                ? Icons.wifi_tethering_rounded
                : Icons.portable_wifi_off_rounded,
            text: m.isOnline
                ? 'Last update ${Fmt.ago(DateTime.now().toUtc().difference(m.lastSeen))}'
                : 'Last seen ${Fmt.ago(DateTime.now().toUtc().difference(m.lastSeen))}. They stay in the group, as their phone may just be out of signal.',
          ),
          const SizedBox(height: AppSpacing.xxl),
          SecondaryButton(
            label: 'Report or block',
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Reporting arrives with the safety stage. Leave the group to stop sharing now.',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
