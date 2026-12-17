import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../groups/application/groups_providers.dart';
import '../../groups/domain/group_models.dart';

/// A server-pushed "riders heading your way" suggestion. Auto-join is off in
/// V1: the rider always chooses.
class GroupDiscoveryScreen extends ConsumerStatefulWidget {
  const GroupDiscoveryScreen({super.key});

  @override
  ConsumerState<GroupDiscoveryScreen> createState() =>
      _GroupDiscoveryScreenState();
}

class _GroupDiscoveryScreenState extends ConsumerState<GroupDiscoveryScreen> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(
      const Duration(seconds: 1),
      (_) => mounted ? setState(() {}) : null,
    );
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = ref.watch(previewSuggestionProvider);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Group discovery')),
        body: EmptyState(
          icon: Icons.groups_2_outlined,
          title: 'No suggestions right now',
          message: 'When opted-in riders are heading the same way within ~300 m for a couple of minutes, you\'ll get a suggestion here.',
          actionLabel: 'Privacy settings',
          onAction: () => context.push(Routes.privacy),
        ),
      );
    }
    final left = s.expiresAt.difference(DateTime.now().toUtc());
    final secs = left.isNegative ? 0 : left.inSeconds;

    return Scaffold(
      appBar: AppBar(title: const Text('Group discovery')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [
                  GradientCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RIDERS HEADING YOUR WAY',
                          style: AppTypography.overline.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          '${s.riders.length} riders nearby',
                          style: t.headlineMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.routeHint,
                          style: t.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        SizedBox(
                          height: 44,
                          child: Stack(
                            children: [
                              for (var i = 0; i < s.riders.length; i++)
                                Positioned(
                                  left: i * 30.0,
                                  child: RiderAvatar(
                                    name: s.riders[i].firstName,
                                    size: 44,
                                    ringColor: Colors.white,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const SectionHeader(title: 'Who\'s there'),
                  RepsiCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        for (final r in s.riders)
                          ListTile(
                            leading: RiderAvatar(name: r.firstName, size: 36),
                            title: Text(r.firstName),
                            subtitle: Text(
                              '${r.distanceBucket} ${r.direction == RelativeDirection.ahead
                                  ? 'ahead'
                                  : r.direction == RelativeDirection.behind
                                  ? 'behind'
                                  : 'alongside'}',
                            ),
                            trailing: Text(
                              '~${r.speedKmh} km/h',
                              style: t.labelMedium,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  RepsiCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lock_outline_rounded,
                          color: AppColors.flameBright,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            'If you join, group members see your live position on the map. You can leave at any time and sharing stops immediately.',
                            style: t.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const PreviewBanner(
                    message: 'Preview suggestion — live matching arrives in Stage 8.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                AppSpacing.lg,
              ),
              child: Column(
                children: [
                  Text(
                    'Suggestion expires in ${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}',
                    style: t.labelMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PrimaryButton(
                    label: 'Join group ride',
                    icon: Icons.group_add_rounded,
                    onPressed: secs == 0
                        ? null
                        : () => context.pushReplacement(
                            Routes.liveGroup('preview'),
                          ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SecondaryButton(
                    label: 'Not now',
                    onPressed: () => context.pop(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
