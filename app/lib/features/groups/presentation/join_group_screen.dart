import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../application/groups_providers.dart';
import '../application/invite_links.dart';
import '../data/groups_repository.dart';
import 'member_words.dart';

/// Opens the join screen for an invite link, unless the rider is still signing
/// in or setting up: then the app shell does it once they are through.
void openPendingInvite(WidgetRef ref) {
  final router = ref.read(routerProvider);
  if (Routes.beforeHome.contains(router.state.matchedLocation)) return;
  final code = ref.read(pendingInviteProvider.notifier).take();
  if (code != null) router.push(Routes.join(code));
}

/// Where an invite link leads. Joining shows the rider's place to the group
/// on every ride, so it takes a tap, never just opening the link.
class JoinGroupScreen extends ConsumerStatefulWidget {
  const JoinGroupScreen({super.key, required this.code});
  final String code;

  @override
  ConsumerState<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends ConsumerState<JoinGroupScreen> {
  bool _busy = false;
  String? _problem;

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final id = await ref.read(myGroupsProvider.notifier).join(widget.code);
      if (mounted) context.pushReplacement(Routes.liveGroup(id));
    } catch (e) {
      if (mounted) setState(() => _problem = describeGroupError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.lg,
          AppSpacing.page,
          AppSpacing.xxl,
        ),
        children: [
          Text('You\'re invited to a group', style: t.displaySmall),
          const SizedBox(height: AppSpacing.lg),
          Text(
            widget.code,
            style: AppTypography.metricL.copyWith(letterSpacing: 5),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(groupSharingNote, style: t.bodyMedium),
          const SizedBox(height: AppSpacing.xxl),
          if (_problem != null) ...[
            Text(
              _problem!,
              style: t.bodyMedium?.copyWith(color: AppColors.text),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          PrimaryButton(label: 'Join', loading: _busy, onPressed: _join),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(
            label: 'Not now',
            onPressed: () =>
                context.canPop() ? context.pop() : context.go(Routes.home),
          ),
        ],
      ),
    );
  }
}
