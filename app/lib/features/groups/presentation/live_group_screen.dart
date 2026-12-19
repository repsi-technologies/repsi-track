import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/route_line.dart';
import '../../../core/preview/sample_data.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/states.dart';
import '../application/groups_providers.dart';
import '../domain/group_models.dart';

/// Live group map + member list (draggable sheet). Positions are preview
/// data until the live-update pipeline (Stage 6); the member list itself is
/// real when the group exists on the server.
class LiveGroupScreen extends ConsumerWidget {
  const LiveGroupScreen({super.key, required this.groupId});
  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(previewLiveMembersProvider);
    final real = groupId == 'preview'
        ? null
        : ref.watch(groupMembersProvider(groupId));
    final groups = ref.watch(myGroupsProvider).value ?? const [];
    final name =
        groups.where((g) => g.id == groupId).map((g) => g.name).firstOrNull ??
        'Sunrise Riders';

    // Merge: real members (names/status) + preview positions when available.
    final members = real?.value?.isNotEmpty == true ? real!.value! : preview;
    final positioned = members.where((m) => m.position != null).toList();
    final me = preview.where((m) => m.userId == 'me').firstOrNull?.position;

    if (members.isEmpty && real?.isLoading != true) {
      return Scaffold(
        appBar: AppBar(title: Text(name)),
        body: const EmptyState(
          title: 'No riders yet',
          message: 'Share the invite code so riders can join.',
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: RepsiMap(
              center: me ?? SampleData.cubbonPark,
              zoom: 15,
              route: preview.isEmpty
                  ? RouteLine.empty
                  : RouteLine.through(SampleData.liveRoute),
              me: me,
              riders: [
                for (final m in positioned)
                  if (m.userId != 'me')
                    MapRider(
                      id: m.userId,
                      name: m.name,
                      position: m.position!,
                      online: m.isOnline,
                      isLeader: m.isLeader,
                    ),
              ],
              onRiderTap: (r) => context.push(Routes.member(groupId, r.id)),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  MapButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    onTap: () => context.pop(),
                  ),
                ],
              ),
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.36,
            minChildSize: 0.16,
            maxChildSize: 0.85,
            snap: true,
            builder: (context, scroll) => Material(
              color: AppColors.background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppSpacing.radiusSheet),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.md,
                  AppSpacing.page,
                  AppSpacing.xxl,
                ),
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.borderStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(name, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    '${members.where((m) => m.isOnline).length} of ${members.length} riding now',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DividedColumn(
                    children: [
                      for (final m in members)
                        _MemberRow(
                          member: m,
                          onTap: () =>
                              context.push(Routes.member(groupId, m.userId)),
                        ),
                    ],
                  ),
                  if (real == null || real.value?.isEmpty == true) ...[
                    const SizedBox(height: AppSpacing.md),
                    const PreviewBanner(
                      message:
                          'Sample positions, shown in development builds only.',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.onTap});
  final GroupMember member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (member.status) {
      MemberStatus.active => AppColors.flame,
      MemberStatus.paused => AppColors.warning,
      _ => AppColors.textMuted,
    };
    final sub = [
      if (member.isLeader) 'Leader',
      member.status.label,
      if (member.distanceFromLeaderM != null && !member.isLeader)
        '${Fmt.metres(member.distanceFromLeaderM!)} behind',
      if (member.status == MemberStatus.offline)
        'seen ${Fmt.ago(DateTime.now().toUtc().difference(member.lastSeen))}',
    ].join(', ');
    return ListTile(
      onTap: onTap,
      leading: RiderAvatar(
        name: member.name,
        badge: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.background, width: 2.5),
          ),
        ),
      ),
      title: Text(member.name, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: member.speedMps != null && member.isOnline
          ? Text(
              '${Fmt.kmh(member.speedMps!)} km/h',
              style: AppTypography.metricM.copyWith(fontSize: 24),
            )
          : null,
    );
  }
}
