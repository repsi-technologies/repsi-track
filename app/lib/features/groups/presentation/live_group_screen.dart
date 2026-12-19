import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/route_line.dart';
import '../../../core/preview/sample_data.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../core/widgets/states.dart';
import '../application/group_live_controller.dart';
import '../application/groups_providers.dart';
import '../domain/group_models.dart';
import 'member_words.dart';

/// Live group map with the member list in a sheet. Without anyone to show on
/// a map, just the list.
class LiveGroupScreen extends ConsumerWidget {
  const LiveGroupScreen({super.key, required this.groupId});
  final String groupId;

  static const _sheetSize = 0.36;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = groupId == previewGroupId;
    final live = preview
        ? const GroupLive(loaded: true, listening: true)
        : ref.watch(groupLiveProvider(groupId));
    final members = ref.watch(groupMembersProvider(groupId));
    final group = (ref.watch(myGroupsProvider).value ?? const <RideGroup>[])
        .where((g) => g.id == groupId)
        .firstOrNull;
    final name = group?.name ?? (preview ? 'Sunrise Riders' : 'Group');

    if (live.notMember) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          title: 'Not in this group',
          message:
              'You left it, or it has closed. Ask for the code to join again.',
        ),
      );
    }
    if (members.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(name)),
        body: live.unreachable
            ? ErrorState(
                message: 'The group can\'t be reached',
                onRetry: ref.read(groupLiveProvider(groupId).notifier).refresh,
              )
            : const LoadingView(),
      );
    }

    final me = members.where((m) => m.isMe).firstOrNull;
    List<Widget> panel(bool onMap) => _panel(
      context,
      name: name,
      group: group,
      live: live,
      members: members,
      me: me,
      now: ref.watch(clockProvider)(),
      onMap: onMap,
    );

    final placed = [
      for (final m in members)
        if (m.position != null) m,
    ];
    if (placed.isEmpty) {
      return ReadableWidth(
        child: Scaffold(
          appBar: AppBar(),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              0,
              AppSpacing.page,
              AppSpacing.xxxl,
            ),
            children: panel(false),
          ),
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => RepsiMap(
                center: placed.first.position!,
                route: preview
                    ? RouteLine.through(SampleData.liveRoute)
                    : RouteLine.empty,
                fitRiders: true,
                riderPadding: EdgeInsets.fromLTRB(
                  AppSpacing.xxxl,
                  MediaQuery.paddingOf(context).top + 88,
                  AppSpacing.xxxl,
                  box.maxHeight * _sheetSize + AppSpacing.xxxl,
                ),
                me: me?.position,
                riders: [
                  for (final m in placed)
                    if (!m.isMe)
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
            initialChildSize: _sheetSize,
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
                  ...panel(true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _panel(
    BuildContext context, {
    required String name,
    required RideGroup? group,
    required GroupLive live,
    required List<GroupMember> members,
    required GroupMember? me,
    required DateTime now,
    required bool onMap,
  }) {
    final t = Theme.of(context).textTheme;
    final riding = members.where((m) => m.isOnline).length;
    return [
      Text(name, style: onMap ? t.headlineMedium : t.displaySmall),
      const SizedBox(height: 4),
      Text(
        riding == 0
            ? 'Nobody is riding now. Riders appear on a map here as soon as they set off.'
            : '$riding of ${members.length} riding now',
        style: t.bodyMedium,
      ),
      if (live.unreachable) ...[
        const SizedBox(height: AppSpacing.md),
        const InfoRow(
          icon: Icons.cloud_off_rounded,
          text: 'No connection to the group. You see where everyone was before it dropped.',
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      DividedColumn(
        children: [
          for (final m in members)
            _MemberRow(
              member: m,
              line: memberLine(m, me: me, now: now),
              now: now,
              onTap: () => context.push(Routes.member(groupId, m.userId)),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      if (group != null) ...[
        SecondaryButton(
          label: 'Invite riders',
          onPressed: () =>
              SharePlus.instance.share(ShareParams(text: group.inviteText)),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
      if (groupId == previewGroupId)
        const PreviewBanner(
          message: 'Sample riders, shown in development builds only.',
        )
      else
        Text(groupSharingNote, style: t.bodySmall),
    ];
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.line,
    required this.now,
    required this.onTap,
  });
  final GroupMember member;
  final String line;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = member.isMe ? 'You' : member.name;
    return ListTile(
      onTap: onTap,
      leading: RiderAvatar(
        name: member.name,
        badge: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: memberColor(member),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.background, width: 2.5),
          ),
        ),
      ),
      title: Text(name, overflow: TextOverflow.ellipsis),
      subtitle: Text(line, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing:
          member.speedMps != null &&
              member.status == MemberStatus.active &&
              !member.standsStill(now)
          ? Text(
              '${Fmt.kmh(member.speedMps!)} km/h',
              style: AppTypography.metricM.copyWith(fontSize: 24),
            )
          : null,
    );
  }
}
