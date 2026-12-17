import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/avatar.dart';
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
          icon: Icons.person_off_outlined,
          title: 'Rider not found',
          message: 'They may have left the group.',
        ),
      );
    }
    final statusColor = switch (m.status) {
      MemberStatus.active => AppColors.success,
      MemberStatus.paused => AppColors.warning,
      _ => AppColors.textMuted,
    };

    return Scaffold(
      appBar: AppBar(title: Text(m.name)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          Row(
            children: [
              RiderAvatar(
                name: m.name,
                size: 64,
                ringColor: m.isLeader ? AppColors.flame : null,
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.name, style: t.titleLarge),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusPill(
                          label: m.status.label,
                          color: statusColor,
                          dense: true,
                        ),
                        if (m.isLeader)
                          const StatusPill(
                            label: 'Leader',
                            color: AppColors.flame,
                            icon: Icons.star_rounded,
                            dense: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          if (m.position != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              child: SizedBox(
                height: 200,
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
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          RepsiCard(
            child: MetricRow(
              children: [
                MetricTile(
                  label: 'Speed',
                  value: m.speedMps == null ? '—' : Fmt.kmh(m.speedMps!),
                  unit: 'km/h',
                  size: MetricSize.small,
                ),
                MetricTile(
                  label: 'Ridden',
                  value: m.rideDistanceM == null
                      ? '—'
                      : Fmt.km(m.rideDistanceM!),
                  unit: 'km',
                  size: MetricSize.small,
                ),
                MetricTile(
                  label: 'From leader',
                  value: m.distanceFromLeaderM == null
                      ? '—'
                      : Fmt.metres(m.distanceFromLeaderM!),
                  size: MetricSize.small,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          RepsiCard(
            child: Row(
              children: [
                Icon(
                  m.isOnline
                      ? Icons.wifi_tethering_rounded
                      : Icons.portable_wifi_off_rounded,
                  color: statusColor,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    m.isOnline
                        ? 'Last update ${Fmt.ago(DateTime.now().toUtc().difference(m.lastSeen))}'
                        : 'Offline since ${Fmt.ago(DateTime.now().toUtc().difference(m.lastSeen))}. They stay in the group — their phone may be in a dead zone.',
                    style: t.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          SecondaryButton(
            label: 'Report or block',
            icon: Icons.flag_outlined,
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
