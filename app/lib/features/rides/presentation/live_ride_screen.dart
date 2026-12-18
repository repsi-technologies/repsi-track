import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/preview/sample_data.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/hold_button.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status.dart';
import '../../groups/application/groups_providers.dart';
import '../../groups/domain/group_models.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../application/device_status.dart';
import '../application/network_status.dart';
import '../../sync/application/sync_controller.dart';
import '../application/rides_providers.dart';
import '../domain/ride_models.dart';

class LiveRideScreen extends ConsumerStatefulWidget {
  const LiveRideScreen({super.key});

  @override
  ConsumerState<LiveRideScreen> createState() => _LiveRideScreenState();
}

class _LiveRideScreenState extends ConsumerState<LiveRideScreen> {
  // Preview (dev builds, no ride running) keeps its own fake clock.
  bool _previewPaused = false;
  Duration _previewExtra = Duration.zero;
  Timer? _tick;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Repaints the ride clock once a second.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (!_previewPaused) _previewExtra += const Duration(seconds: 1);
      });
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  RideRecorder get _recorder => ref.read(rideRecorderProvider.notifier);
  bool get _real => ref.read(rideRecorderProvider).active;

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _togglePause() {
    HapticFeedback.mediumImpact();
    if (!_real) {
      setState(() => _previewPaused = !_previewPaused);
      return;
    }
    final paused = ref.read(rideRecorderProvider).phase == RecorderPhase.paused;
    _guard(paused ? _recorder.resume : _recorder.pause);
  }

  Future<void> _finish() async {
    if (!_real) {
      context.pushReplacement(Routes.rideSummary('r1'));
      return;
    }
    await _guard(() async {
      final id = await _recorder.finish();
      if (mounted) context.pushReplacement(Routes.rideSummary(id));
    });
  }

  Future<void> _discard() async {
    if (_real) await _guard(_recorder.discard);
    if (mounted) context.go(Routes.home);
  }

  Future<void> _confirmFinish() async {
    await showModalBottomSheet<void>(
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
          children: [
            Text(
              'Finish this ride?',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Your ride is saved on this phone and syncs when you\'re online.',
              style: Theme.of(ctx).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xxl),
            HoldToConfirmButton(
              label: 'FINISH',
              icon: Icons.flag_rounded,
              color: AppColors.flame,
              size: 120,
              holdDuration: const Duration(milliseconds: 1200),
              caption: 'Hold to finish',
              onConfirmed: () {
                Navigator.of(ctx).pop();
                _finish();
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _confirmDiscard();
              },
              child: const Text(
                'Discard ride',
                style: TextStyle(color: AppColors.danger),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard ride?'),
        content: const Text(
          'This deletes the route and stats for this ride. It can\'t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep riding'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Discard',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _discard();
  }

  /// Snapshot of the real ride for the shared UI below.
  LiveRideSnapshot _snapshot(RecorderState rec, DateTime now) {
    final paused = rec.phase == RecorderPhase.paused;
    final fresh =
        rec.lastFixAt != null &&
        now.difference(rec.lastFixAt!) < const Duration(seconds: 15);
    return LiveRideSnapshot(
      elapsed: rec.elapsedAt(now),
      distanceM: rec.distanceM,
      speedMps: paused || !fresh ? 0 : rec.speedMps,
      avgSpeedMps: rec.avgSpeedMps,
      maxSpeedMps: rec.maxSpeedMps,
      elevationGainM: rec.elevationGainM,
      caloriesKcal: rec.caloriesKcal,
      route: rec.route,
      lastFix: rec.lastFix,
      gpsAccuracyM: fresh ? rec.lastAccuracyM : null,
      online: ref.watch(networkStatusProvider).value?.online ?? false,
      batteryPct: ref.watch(batteryLevelProvider).value,
      pendingPoints: ref.watch(pendingPointCountProvider).value ?? 0,
      lastSync: ref.watch(syncControllerProvider).lastSyncAt,
      groupRiders: 0,
      paused: paused,
    );
  }

  @override
  Widget build(BuildContext context) {
    final rec = ref.watch(rideRecorderProvider);
    final real = rec.active;
    final now = ref.watch(clockProvider)();
    final preview = real ? null : ref.watch(previewLiveRideProvider);
    if (!real && preview == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.pedal_bike_rounded,
          title: 'No ride in progress',
          message: 'Start a ride from the home screen.',
        ),
      );
    }
    final ride = real ? _snapshot(rec, now) : preview!;
    final paused = real ? ride.paused : _previewPaused;
    final elapsed = real ? ride.elapsed : ride.elapsed + _previewExtra;
    final members = real
        ? const <GroupMember>[]
        : ref
              .watch(previewLiveMembersProvider)
              .where((m) => m.userId != 'me')
              .toList();

    final banners = <Widget>[
      if (!real)
        const PreviewBanner(
          message: 'Preview — sample ride shown in dev builds.',
        )
      else if (rec.stale)
        _Notice(
          icon: Icons.history_rounded,
          text:
              'This ride was left unfinished at ${Fmt.time(rec.lastFixAt ?? rec.startedAt!)}. Finish it, or resume if you\'re still riding.',
        )
      else if (rec.gpsIssue != null)
        _Notice(
          icon: Icons.gps_off_rounded,
          text: rec.phase == RecorderPhase.paused
              ? '${rec.gpsIssue!} Ride paused.'
              : rec.gpsIssue!,
          action: rec.phase == RecorderPhase.paused ? 'Resume' : 'Retry',
          onAction: () => _guard(_recorder.retryGps),
          danger: true,
        )
      else if (rec.phase == RecorderPhase.recording &&
          ride.gpsAccuracyM == null)
        const _Notice(
          icon: Icons.satellite_alt_rounded,
          text: 'Finding GPS… Recording starts with the first good fix.',
        )
      else if (rec.recovered)
        const _Notice(
          icon: Icons.restore_rounded,
          text: 'Ride recovered after the app closed. Nothing was lost.',
        ),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: Stack(
          children: [
            Positioned.fill(
              child: RepsiMap(
                center: ride.position ?? SampleData.cubbonPark,
                zoom: 15.5,
                route: ride.route,
                me: ride.position,
                start: ride.route.isEmpty ? null : ride.route.first,
                riders: [
                  for (final m in members)
                    if (m.position != null)
                      MapRider(
                        id: m.userId,
                        name: m.name,
                        position: m.position!,
                        online: m.isOnline,
                        isLeader: m.isLeader,
                      ),
                ],
              ),
            ),
            // Top fade so status chips stay legible over bright tiles.
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 160,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xE60B0C0E), Color(0x000B0C0E)],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _GlassIcon(
                          icon: Icons.keyboard_arrow_down_rounded,
                          tooltip: 'Minimise',
                          onTap: () => context.go(Routes.home),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _StatusStrip(
                            ride: ride,
                            onTap: () => context.push(Routes.network),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        _GlassIcon(
                          icon: Icons.sos_rounded,
                          tooltip: 'SOS',
                          color: AppColors.danger,
                          onTap: () => context.push(Routes.safety),
                        ),
                      ],
                    ),
                    for (final b in banners) ...[
                      const SizedBox(height: AppSpacing.sm),
                      b,
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _RidePanel(
                ride: ride,
                elapsed: elapsed,
                paused: paused,
                onPause: _togglePause,
                onFinish: _confirmFinish,
                onGroup: () => context.push(
                  real ? Routes.groups : Routes.liveGroup('preview'),
                ),
                onShare: () => context.push(Routes.share),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
    this.danger = false,
  });
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final bool danger;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 6, 6, 6),
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: 0.94),
      border: Border.all(color: danger ? AppColors.danger : AppColors.border),
      borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
    ),
    child: Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: danger ? AppColors.danger : AppColors.flameBright,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({required this.ride, required this.onTap});
  final LiveRideSnapshot ride;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gps = GpsQuality.fromAccuracy(ride.gpsAccuracyM);
    return Semantics(
      button: true,
      label:
          '${gps.label}, ${ride.online ? 'online' : 'offline'}, battery ${ride.batteryPct == null ? 'unknown' : '${ride.batteryPct} percent'}. Tap for details',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface.withValues(alpha: 0.92),
        shape: const StadiumBorder(side: BorderSide(color: AppColors.border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Chip(
                  icon: Icons.gps_fixed_rounded,
                  label: 'GPS',
                  color: gps.color,
                ),
                _Chip(
                  icon: ride.online
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_rounded,
                  label: ride.online ? 'Live' : 'Offline',
                  color: ride.online ? AppColors.success : AppColors.warning,
                ),
                _Chip(
                  icon: Icons.battery_5_bar_rounded,
                  label: ride.batteryPct == null ? '—' : '${ride.batteryPct}%',
                  color: (ride.batteryPct ?? 100) < 15
                      ? AppColors.danger
                      : AppColors.text,
                ),
                _Chip(
                  icon: Icons.groups_2_rounded,
                  label: '${ride.groupRiders}',
                  color: AppColors.flameBright,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 4),
      Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: AppColors.text, fontWeight: FontWeight.w600),
      ),
    ],
  );
}

class _GlassIcon extends StatelessWidget {
  const _GlassIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: AppColors.surface.withValues(alpha: 0.92),
      shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: 48,
          child: Icon(icon, color: color ?? AppColors.text),
        ),
      ),
    ),
  );
}

class _RidePanel extends StatelessWidget {
  const _RidePanel({
    required this.ride,
    required this.elapsed,
    required this.paused,
    required this.onPause,
    required this.onFinish,
    required this.onGroup,
    required this.onShare,
  });

  final LiveRideSnapshot ride;
  final Duration elapsed;
  final bool paused;
  final VoidCallback onPause;
  final VoidCallback onFinish;
  final VoidCallback onGroup;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusSheet),
        ),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: paused
                    ? const Padding(
                        key: ValueKey('paused'),
                        padding: EdgeInsets.only(bottom: AppSpacing.sm),
                        child: StatusPill(
                          label: 'PAUSED',
                          color: AppColors.warning,
                          icon: Icons.pause_rounded,
                        ),
                      )
                    : const SizedBox(key: ValueKey('running')),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    flex: 5,
                    child: MetricTile(
                      label: 'Speed',
                      value: paused ? '0.0' : Fmt.kmh(ride.speedMps),
                      unit: 'km/h',
                      size: MetricSize.large,
                      valueColor: paused ? AppColors.textMuted : AppColors.text,
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        MetricTile(
                          label: 'Distance',
                          value: Fmt.km(ride.distanceM, decimals: 2),
                          unit: 'km',
                          align: CrossAxisAlignment.end,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        MetricTile(
                          label: 'Time',
                          value: Fmt.duration(elapsed),
                          size: MetricSize.small,
                          align: CrossAxisAlignment.end,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.md,
                  horizontal: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
                ),
                child: MetricRow(
                  children: [
                    MetricTile(
                      label: 'Avg',
                      value: Fmt.kmh(ride.avgSpeedMps),
                      unit: 'km/h',
                      size: MetricSize.small,
                      align: CrossAxisAlignment.center,
                    ),
                    MetricTile(
                      label: 'Max',
                      value: Fmt.kmh(ride.maxSpeedMps),
                      unit: 'km/h',
                      size: MetricSize.small,
                      align: CrossAxisAlignment.center,
                    ),
                    MetricTile(
                      label: 'Climb',
                      value: '${ride.elevationGainM.round()}',
                      unit: 'm',
                      size: MetricSize.small,
                      align: CrossAxisAlignment.center,
                    ),
                    MetricTile(
                      label: 'kcal',
                      value: '${ride.caloriesKcal ?? '—'}',
                      size: MetricSize.small,
                      align: CrossAxisAlignment.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RoundControl(
                    icon: Icons.groups_2_rounded,
                    label: 'Group',
                    onPressed: onGroup,
                    size: 56,
                  ),
                  RoundControl(
                    icon: paused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    label: paused ? 'Resume' : 'Pause',
                    onPressed: onPause,
                    filled: true,
                    size: 80,
                  ),
                  RoundControl(
                    icon: Icons.stop_rounded,
                    label: 'Finish',
                    onPressed: onFinish,
                    size: 56,
                  ),
                  RoundControl(
                    icon: Icons.ios_share_rounded,
                    label: 'Share',
                    onPressed: onShare,
                    size: 56,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
