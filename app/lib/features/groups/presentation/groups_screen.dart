import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status.dart';
import '../application/groups_providers.dart';
import '../data/groups_repository.dart';
import '../domain/group_models.dart';

/// Groups hub. Create / join / leave are real (Supabase RPCs).
class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(myGroupsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Groups'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Nearby riders',
            icon: const Icon(Icons.radar_rounded),
            onPressed: () => context.push(Routes.nearby),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(myGroupsProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            AppSpacing.xxxl,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    icon: Icons.add_rounded,
                    title: 'Create group',
                    subtitle: 'Get an invite code',
                    onTap: () => _createGroup(context, ref),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _ActionCard(
                    icon: Icons.qr_code_2_rounded,
                    title: 'Join with code',
                    subtitle: '8-character code',
                    onTap: () => _joinGroup(context, ref),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            RepsiCard(
              onTap: () => context.push(Routes.discovery),
              child: Row(
                children: [
                  const LiveDot(),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Find riders on your route',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          'Riders heading the same way, matched automatically',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const SectionHeader(title: 'Your groups'),
            groups.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.xxl),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => ErrorState(
                message: describeGroupError(e),
                onRetry: () => ref.invalidate(myGroupsProvider),
              ),
              data: (list) => list.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.only(top: AppSpacing.xl),
                      child: EmptyState(
                        photo: RidePhotos.group,
                        icon: Icons.groups_2_outlined,
                        title: 'No groups yet',
                        message: 'Create a group and share the code with friends, or join one with a code.',
                      ),
                    )
                  : Column(
                      children: [
                        for (final g in list) ...[
                          _GroupTile(
                            group: g,
                            onLeave: () => _leave(context, ref, g),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createGroup(BuildContext context, WidgetRef ref) async {
    final name = await _askText(
      context,
      title: 'Name your group',
      hint: 'e.g. Sunrise Riders',
      action: 'Create',
      maxLength: 40,
    );
    if (name == null || !context.mounted) return;
    try {
      final g = await ref.read(myGroupsProvider.notifier).create(name);
      if (context.mounted) await _showInvite(context, g);
    } catch (e) {
      if (context.mounted) _snack(context, describeGroupError(e));
    }
  }

  Future<void> _joinGroup(BuildContext context, WidgetRef ref) async {
    final code = await _askText(
      context,
      title: 'Join a group',
      hint: 'Invite code',
      action: 'Join',
      maxLength: 8,
      caps: true,
    );
    if (code == null || !context.mounted) return;
    try {
      final id = await ref.read(myGroupsProvider.notifier).join(code);
      if (context.mounted) {
        _snack(context, 'You joined the group');
        context.push(Routes.liveGroup(id));
      }
    } catch (e) {
      if (context.mounted) _snack(context, describeGroupError(e));
    }
  }

  Future<void> _leave(BuildContext context, WidgetRef ref, RideGroup g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Leave ${g.name}?'),
        content: Text(
          g.isLeader
              ? 'Leadership passes to the next rider. If you\'re the last one, the group closes.'
              : 'You can rejoin with the invite code.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Leave',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(myGroupsProvider.notifier).leave(g.id);
    } catch (e) {
      if (context.mounted) _snack(context, describeGroupError(e));
    }
  }
}

void _snack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

Future<String?> _askText(
  BuildContext context, {
  required String title,
  required String hint,
  required String action,
  required int maxLength,
  bool caps = false,
}) {
  final c = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        0,
        AppSpacing.xxl,
        MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: c,
            autofocus: true,
            maxLength: maxLength,
            textCapitalization: caps
                ? TextCapitalization.characters
                : TextCapitalization.words,
            inputFormatters: caps
                ? [
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                    _UpperCase(),
                  ]
                : null,
            style: caps
                ? AppTypography.metricM.copyWith(letterSpacing: 4)
                : null,
            decoration: InputDecoration(hintText: hint),
            onSubmitted: (v) =>
                Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim()),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: action,
            onPressed: () => Navigator.pop(
              ctx,
              c.text.trim().isEmpty ? null : c.text.trim(),
            ),
          ),
        ],
      ),
    ),
  );
}

class _UpperCase extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}

Future<void> _showInvite(
  BuildContext context,
  RideGroup g,
) => showModalBottomSheet<void>(
  context: context,
  builder: (ctx) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xxl,
      0,
      AppSpacing.xxl,
      AppSpacing.xxl,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${g.name} is ready',
          style: Theme.of(ctx).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Share this code with your riders.',
          style: Theme.of(ctx).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xl),
        _InviteCode(code: g.inviteCode),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: 'Share invite',
          icon: Icons.ios_share_rounded,
          onPressed: () => SharePlus.instance.share(
            ShareParams(
              text:
                  'Ride with me on REPSI TRACK — join "${g.name}" with code ${g.inviteCode}',
            ),
          ),
        ),
      ],
    ),
  ),
);

class _InviteCode extends StatelessWidget {
  const _InviteCode({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surfaceRaised,
    borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
    child: InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
      onTap: () {
        Clipboard.setData(ClipboardData(text: code));
        _snack(context, 'Code copied');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              code,
              style: AppTypography.metricL.copyWith(
                letterSpacing: 6,
                color: AppColors.flameBright,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            const Icon(
              Icons.copy_rounded,
              size: 20,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RepsiCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.flameSoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
            ),
            child: Icon(icon, color: AppColors.flameBright),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: t.titleSmall),
          Text(subtitle, style: t.bodySmall),
        ],
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.group, required this.onLeave});
  final RideGroup group;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RepsiCard(
      onTap: () => context.push(Routes.liveGroup(group.id)),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          const Icon(Icons.groups_2_rounded, color: AppColors.flameBright),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        group.name,
                        style: t.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (group.isLeader) ...[
                      const SizedBox(width: AppSpacing.sm),
                      const StatusPill(
                        label: 'Leader',
                        color: AppColors.flame,
                        dense: true,
                      ),
                    ],
                  ],
                ),
                Text('Code ${group.inviteCode}', style: t.bodySmall),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Group options',
            onSelected: (v) {
              if (v == 'share') {
                SharePlus.instance.share(
                  ShareParams(
                    text:
                        'Join "${group.name}" on REPSI TRACK with code ${group.inviteCode}',
                  ),
                );
              } else if (v == 'leave') {
                onLeave();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'share', child: Text('Share invite')),
              PopupMenuItem(
                value: 'leave',
                child: Text(
                  'Leave group',
                  style: TextStyle(color: AppColors.danger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
