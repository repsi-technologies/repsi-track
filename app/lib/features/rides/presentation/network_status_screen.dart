import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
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
      appBar: AppBar(),
      body: net.when(
        loading: () => const LoadingView(message: 'Checking connection…'),
        error: (e, _) => ErrorState(
          message: 'Couldn\'t read network state',
          onRetry: () => ref.invalidate(networkStatusProvider),
        ),
        data: (s) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            0,
            AppSpacing.page,
            AppSpacing.page,
          ),
          children: [
            Text(
              s.headline.toUpperCase(),
              semanticsLabel: s.headline,
              style: t.displayLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              s.online
                  ? 'Rides upload automatically.'
                  : 'Rides are saved on this phone and upload later.',
              style: t.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xxl),
            DividedColumn(
              children: [
                _Row(
                  icon: Icons.wifi_rounded,
                  label: 'Network',
                  value: s.label,
                ),
                _Row(
                  icon: Icons.public_rounded,
                  label: 'Internet reachable',
                  value: s.internetReachable ? 'Yes' : 'No',
                  valueColor: s.internetReachable
                      ? AppColors.text
                      : AppColors.warning,
                ),
                _Row(
                  icon: Icons.cloud_upload_outlined,
                  label: 'Points not uploaded yet',
                  value: '$pending',
                  valueColor: pending > 0 ? AppColors.warning : AppColors.text,
                ),
                _Row(
                  icon: Icons.history_rounded,
                  label: 'Last upload',
                  value: sync.lastSyncAt == null
                      ? 'Not yet'
                      : Fmt.ago(now.difference(sync.lastSyncAt!)),
                ),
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
            if (sync.phase == SyncPhase.retrying && sync.lastError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(sync.lastError!, style: t.bodySmall),
            ],
            if (pending > 0 && sync.phase != SyncPhase.unavailable) ...[
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(
                onPressed: s.online && sync.phase != SyncPhase.syncing
                    ? () => ref
                          .read(syncControllerProvider.notifier)
                          .syncNow(force: true)
                    : null,
                child: Text(
                  sync.phase == SyncPhase.syncing ? 'Uploading…' : 'Upload now',
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            const InfoRow(
              icon: Icons.shield_outlined,
              text: 'Your ride never depends on the network. Every GPS point is saved on this phone first, so nothing is lost in dead zones.',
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
