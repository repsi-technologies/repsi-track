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
        appBar: AppBar(),
        body: EmptyState(
          title: 'No suggestions right now',
          message: 'Ride within about 300 m of others heading the same way for a couple of minutes, and you\'ll get a suggestion here. Both of you need to allow it.',
          actionLabel: 'Privacy settings',
          onAction: () => context.push(Routes.privacy),
        ),
      );
    }
    final left = s.expiresAt.difference(DateTime.now().toUtc());
    final secs = left.isNegative ? 0 : left.inSeconds;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                children: [
                  Text(
                    '${s.riders.length} RIDERS GOING YOUR WAY',
                    style: t.displayLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(s.routeHint, style: t.bodyMedium),
                  const SizedBox(height: AppSpacing.xxl),
                  DividedColumn(
                    children: [
                      for (final r in s.riders)
                        ListTile(
                          leading: RiderAvatar(name: r.firstName),
                          title: Text(r.firstName),
                          subtitle: Text(
                            '${r.distanceBucket} ${r.direction == RelativeDirection.ahead
                                ? 'ahead'
                                : r.direction == RelativeDirection.behind
                                ? 'behind'
                                : 'alongside'}',
                          ),
                          trailing: Text(
                            '${r.speedKmh} km/h',
                            style: AppTypography.metricM.copyWith(fontSize: 24),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  const InfoRow(
                    icon: Icons.lock_outline_rounded,
                    text: 'If you join, group members see your live position on the map. Leave at any time and sharing stops immediately.',
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const PreviewBanner(
                    message:
                        'Sample suggestion, shown in development builds only.',
                  ),
                  const SizedBox(height: AppSpacing.lg),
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
