import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/di/providers.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../application/groups_providers.dart';
import '../data/groups_repository.dart';
import '../domain/group_models.dart';
import 'member_words.dart';

/// Groups hub. Create / join / leave are real (Supabase RPCs).
class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(myGroupsProvider);
    // Always empty until discovery is built (Stage 8).
    final discovery = ref.watch(previewDataProvider);
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (discovery)
            TextButton(
              onPressed: () => context.push(Routes.nearby),
              child: const Text('Nearby riders'),
            ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(myGroupsProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            0,
            AppSpacing.page,
            AppSpacing.xxxl,
          ),
          children: [
            Text(
              'GROUPS',
              semanticsLabel: 'Groups',
              style: Theme.of(context).textTheme.displayLarge,
            ),
            const SizedBox(height: AppSpacing.xxl),
            PrimaryButton(
              label: 'Create a group',
              onPressed: () => _createGroup(context, ref),
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: 'Join with a code',
              onPressed: () => _joinGroup(context, ref),
            ),
            if (discovery) ...[
              const SizedBox(height: AppSpacing.lg),
              SettingsTile(
                icon: Icons.radar_rounded,
                title: 'Find riders on your route',
                subtitle: 'Suggests riders heading the same way',
                onTap: () => context.push(Routes.discovery),
              ),
            ],
            const SizedBox(height: AppSpacing.xxxl),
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
                  ? Text(
                      'None yet. Create a group and share its code with friends, or join one with a code.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  : DividedColumn(
                      children: [
                        for (final g in list)
                          _GroupTile(
                            group: g,
                            onLeave: () => _leave(context, ref, g),
                          ),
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
      note: groupSharingNote,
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
      note: groupSharingNote,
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
              ? 'You stop seeing each other on the map. Leadership passes to the next rider; if you\'re the last one, the group closes.'
              : 'You stop seeing each other on the map. You can rejoin with the invite code.',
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
  required String note,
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
                ? AppTypography.metricM.copyWith(letterSpacing: 3)
                : null,
            decoration: InputDecoration(hintText: hint),
            onSubmitted: (v) =>
                Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim()),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(note, style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.lg),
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

Future<void> _showInvite(BuildContext context, RideGroup g) =>
    showModalBottomSheet<void>(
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
              style: Theme.of(ctx).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Send your riders the invite, or read them this code.',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xl),
            _InviteCode(code: g.inviteCode),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'Share invite',
              onPressed: () =>
                  SharePlus.instance.share(ShareParams(text: g.inviteText)),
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
    borderRadius: BorderRadius.circular(AppSpacing.radius),
    child: InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radius),
      onTap: () {
        Clipboard.setData(ClipboardData(text: code));
        _snack(context, 'Code copied');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(code, style: AppTypography.metricL.copyWith(letterSpacing: 5)),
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

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.group, required this.onLeave});
  final RideGroup group;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => context.push(Routes.liveGroup(group.id)),
      title: Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${group.isLeader ? 'You lead. ' : ''}Code ${group.inviteCode}',
      ),
      trailing: PopupMenuButton<String>(
        tooltip: 'Group options',
        onSelected: (v) {
          if (v == 'share') {
            SharePlus.instance.share(ShareParams(text: group.inviteText));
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
    );
  }
}
