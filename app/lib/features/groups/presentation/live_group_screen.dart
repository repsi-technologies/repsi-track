import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/preview/sample_data.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status.dart';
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
          icon: Icons.groups_2_outlined,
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
              route: SampleData.liveRoute,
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
                  _RoundIcon(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const LiveDot(),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              name,
                              style: Theme.of(context).textTheme.titleSmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${members.where((m) => m.isOnline).length}/${members.length} live',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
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
            builder: (context, scroll) => Container(
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AppSpacing.radiusSheet),
                ),
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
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
                  Text('RIDERS', style: AppTypography.overline),
                  const SizedBox(height: AppSpacing.sm),
                  for (final m in members)
                    _MemberRow(
                      member: m,
                      onTap: () =>
                          context.push(Routes.member(groupId, m.userId)),
                    ),
                  if (real == null || real.value?.isEmpty == true) ...[
                    const SizedBox(height: AppSpacing.md),
                    const PreviewBanner(
                      message: 'Preview positions — live member tracking arrives in Stage 6.',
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
    final t = Theme.of(context).textTheme;
    final color = switch (member.status) {
      MemberStatus.active => AppColors.success,
      MemberStatus.paused => AppColors.warning,
      MemberStatus.offline => AppColors.textMuted,
      _ => AppColors.textMuted,
    };
    final sub = [
      member.status.label,
      if (member.distanceFromLeaderM != null && !member.isLeader)
        '${Fmt.metres(member.distanceFromLeaderM!)} behind',
      if (member.status == MemberStatus.offline)
        'seen ${Fmt.ago(DateTime.now().toUtc().difference(member.lastSeen))}',
    ].join(' · ');
    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            RiderAvatar(
              name: member.name,
              ringColor: member.isLeader ? AppColors.flame : null,
              badge: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.background, width: 2),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          member.name,
                          style: t.titleSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (member.isLeader) ...[
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: AppColors.flameBright,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    sub,
                    style: t.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (member.speedMps != null && member.isOnline)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: Fmt.kmh(member.speedMps!),
                      style: AppTypography.metricM.copyWith(fontSize: 16),
                    ),
                    TextSpan(text: ' km/h', style: t.labelSmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: AppColors.surface.withValues(alpha: 0.94),
      shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(dimension: 48, child: Icon(icon)),
      ),
    ),
  );
}
