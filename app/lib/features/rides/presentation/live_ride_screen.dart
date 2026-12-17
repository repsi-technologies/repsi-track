import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../application/rides_providers.dart';
import '../domain/ride_models.dart';

class LiveRideScreen extends ConsumerStatefulWidget {
  const LiveRideScreen({super.key});

  @override
  ConsumerState<LiveRideScreen> createState() => _LiveRideScreenState();
}

class _LiveRideScreenState extends ConsumerState<LiveRideScreen> {
  bool _paused = false;
  Duration _extra = Duration.zero;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Display clock only; the ride engine (Stage 4) will own real elapsed time.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_paused && mounted) {
        setState(() => _extra += const Duration(seconds: 1));
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _togglePause() {
    HapticFeedback.mediumImpact();
    setState(() => _paused = !_paused);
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
                context.pushReplacement(Routes.rideSummary('r1'));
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
    if (ok == true && mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final ride = ref.watch(previewLiveRideProvider);
    if (ride == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.pedal_bike_rounded,
          title: 'No ride in progress',
          message: 'Start a ride from the home screen.',
        ),
      );
    }
    final members = ref
        .watch(previewLiveMembersProvider)
        .where((m) => m.userId != 'me');
    final elapsed = ride.elapsed + _extra;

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
                start: ride.route.first,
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
                    const SizedBox(height: AppSpacing.sm),
                    const PreviewBanner(
                      message: 'Preview — live recording arrives with the ride engine (Stage 4).',
                    ),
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
                paused: _paused,
                onPause: _togglePause,
                onFinish: _confirmFinish,
                onGroup: () => context.push(Routes.liveGroup('preview')),
                onShare: () => context.push(Routes.share),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
          '${gps.label}, ${ride.online ? 'online' : 'offline'}, battery ${ride.batteryPct} percent. Tap for details',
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
                  label: '${ride.batteryPct}%',
                  color: ride.batteryPct < 15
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
                      value: '${ride.caloriesKcal}',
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
