import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status.dart';
import '../../../core/di/providers.dart';
import '../application/network_status.dart';
import '../../sync/application/sync_controller.dart';

class NetworkStatusScreen extends ConsumerWidget {
  const NetworkStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final net = ref.watch(networkStatusProvider);
    final pending = ref.watch(pendingPointCountProvider).value ?? 0;
    final sync = ref.watch(syncControllerProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(title: const Text('Connection')),
      body: net.when(
        loading: () => const LoadingView(message: 'Checking connection…'),
        error: (e, _) => ErrorState(
          message: 'Couldn\'t read network state',
          onRetry: () => ref.invalidate(networkStatusProvider),
        ),
        data: (s) => ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            _Hero(status: s),
            const SizedBox(height: AppSpacing.xl),
            RepsiCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  _Row(
                    icon: Icons.wifi_rounded,
                    label: 'Network',
                    value: s.label,
                  ),
                  const Divider(indent: 56),
                  _Row(
                    icon: Icons.public_rounded,
                    label: 'Internet reachable',
                    value: s.internetReachable ? 'Yes' : 'No',
                    valueColor: s.internetReachable
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                  const Divider(indent: 56),
                  _Row(
                    icon: Icons.cloud_upload_outlined,
                    label: 'Points not uploaded yet',
                    value: '$pending',
                    valueColor: pending > 0
                        ? AppColors.warning
                        : AppColors.text,
                  ),
                  const Divider(indent: 56),
                  _Row(
                    icon: Icons.history_rounded,
                    label: 'Last upload',
                    value: sync.lastSyncAt == null
                        ? '—'
                        : Fmt.ago(now.difference(sync.lastSyncAt!)),
                  ),
                  const Divider(indent: 56),
                  _Row(
                    icon: Icons.sync_rounded,
                    label: 'Upload',
                    value: _syncLabel(sync, pending, now),
                    valueColor: sync.phase == SyncPhase.retrying
                        ? AppColors.warning
                        : null,
                  ),
                ],
              ),
            ),
            if (sync.phase == SyncPhase.retrying && sync.lastError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(sync.lastError!, style: t.bodySmall),
            ],
            if (pending > 0 && sync.phase != SyncPhase.unavailable) ...[
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                onPressed: s.online && sync.phase != SyncPhase.syncing
                    ? () => ref
                          .read(syncControllerProvider.notifier)
                          .syncNow(force: true)
                    : null,
                icon: const Icon(Icons.cloud_upload_rounded),
                label: Text(
                  sync.phase == SyncPhase.syncing ? 'Uploading…' : 'Upload now',
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            RepsiCard(
              color: AppColors.surface,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    color: AppColors.flameBright,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Your ride never depends on the network. Every GPS point is saved on this phone first and uploaded when a connection is available — nothing is lost in dead zones.',
                      style: t.bodySmall,
                    ),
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

String _syncLabel(SyncStatus s, int pending, DateTime now) => switch (s.phase) {
  SyncPhase.syncing => 'Uploading…',
  SyncPhase.offline => 'Waiting for network',
  SyncPhase.retrying =>
    'Retry in ${s.nextRetryAt!.difference(now).inSeconds.clamp(0, 999)} s',
  SyncPhase.signedOut => 'Sign in to upload',
  SyncPhase.unavailable => 'Not on this device',
  SyncPhase.idle => pending == 0 ? 'Up to date' : 'Next check soon',
};

class _Hero extends StatelessWidget {
  const _Hero({required this.status});
  final NetworkStatus status;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final color = status.online ? AppColors.success : AppColors.warning;
    return Column(
      children: [
        const SizedBox(height: AppSpacing.lg),
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.12),
            border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
          ),
          child: Icon(
            status.online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
            size: 52,
            color: color,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(status.headline, style: t.headlineSmall),
        const SizedBox(height: 4),
        StatusPill(
          label: status.online
              ? 'Rides upload automatically'
              : 'Saving rides on this phone',
          color: color,
          icon: status.online ? Icons.podcasts_rounded : Icons.save_alt_rounded,
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: AppColors.textSecondary),
    title: Text(label),
    trailing: Text(
      value,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: valueColor),
    ),
  );
}
