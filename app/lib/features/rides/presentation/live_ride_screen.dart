import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../../core/prefs/ride_prefs.dart';
import '../../../core/preview/sample_data.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/hold_button.dart';
import '../../../core/widgets/map_view.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/slash.dart';
import '../../../core/widgets/status.dart';
import '../../evidence/presentation/log_entry_sheet.dart';
import '../../forecast/application/forecast_providers.dart';
import '../../forecast/domain/forecast_text.dart';
import '../../forecast/presentation/forecast_sheet.dart';
import '../../groups/application/auto_join_controller.dart';
import '../../groups/application/group_live_controller.dart';
import '../../groups/application/group_signals.dart';
import '../../groups/application/groups_providers.dart';
import '../../groups/domain/group_models.dart';
import '../../groups/presentation/signal_sheet.dart';
import '../../road_notes/application/road_notes_providers.dart';
import '../../road_notes/presentation/add_road_note.dart';
import '../../road_notes/presentation/road_note_icon.dart';
import '../../routes/application/offline_maps.dart';
import '../../routes/application/route_follow.dart';
import '../../routes/domain/route_follower.dart';
import '../../safety/application/ride_watch.dart';
import '../../sharing/application/share_controller.dart';
import '../../sharing/presentation/share_link.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../application/device_status.dart';
import '../application/network_status.dart';
import '../application/preflight.dart';
import '../application/screen_wake.dart';
import '../../sync/application/sync_controller.dart';
import '../application/rides_providers.dart';
import '../domain/ride_models.dart';
import 'ride_name_sheet.dart';

final _log = Logger('live_ride');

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

  /// Ticked at the finish: people with the live link are told.
  bool _safe = false;

  /// Longest moving time shown; the estimate between fixes never steps back.
  Duration _shownMoving = Duration.zero;

  late final ScreenWake _setWake;
  late final AppLifecycleListener _lifecycle;
  bool _awake = false;

  @override
  void initState() {
    super.initState();
    _setWake = ref.read(screenWakeProvider);
    ref.listenManual(
      rideRecorderProvider.select((r) => r.phase),
      (_, _) => _syncWake(),
      fireImmediately: true,
    );
    ref.listenManual(
      rideOptionsProvider.select((o) => o.keepScreenOn),
      (_, _) => _syncWake(),
    );
    ref.listenManual(routeFollowProvider.select((f) => f?.status), (_, now) {
      if (now == FollowStatus.offRoute) HapticFeedback.heavyImpact();
    });
    // Android ties "keep on" to the window, and the window may be a new one
    // by the time the rider comes back (docs/04).
    _lifecycle = AppLifecycleListener(onResume: () => _syncWake(force: true));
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
    _lifecycle.dispose();
    if (_awake) _setWake(false);
    super.dispose();
  }

  /// "Keep screen on" applies while a ride records on this screen; a paused
  /// ride lets the phone sleep.
  void _syncWake({bool force = false}) {
    final wanted =
        ref.read(rideRecorderProvider).phase == RecorderPhase.recording &&
        ref.read(rideOptionsProvider).keepScreenOn;
    if (wanted == _awake && !(force && wanted)) return;
    _awake = wanted;
    _setWake(wanted);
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

  /// Straight to the map when there is only one group to show, else to the
  /// Groups tab. The ride goes on either way.
  void _openGroup([String? id]) {
    final active = [
      for (final g in ref.read(myGroupsProvider).value ?? const <RideGroup>[])
        if (g.isActive) g.id,
    ];
    id ??= active.length == 1 ? active.single : null;
    if (id != null) {
      context.push(Routes.liveGroup(id));
    } else {
      // A tab can't lie on top of the tabs: pushing it crashes.
      context.go(Routes.groups);
    }
  }

  Future<void> _finish() async {
    if (!_real) {
      context.pushReplacement(Routes.rideSummary('r1'));
      return;
    }
    await _guard(() async {
      final id = await _recorder.finish(reachedSafely: _safe);
      if (!mounted) return;
      // The ride is saved already; a skipped name leaves it unnamed.
      final name = await showRideNameSheet(context, justFinished: true);
      if (name != null) await _nameRide(id, name);
      if (mounted) context.pushReplacement(Routes.rideSummary(id));
    });
  }

  Future<void> _nameRide(String id, String name) async {
    try {
      await ref.read(rideEditorProvider).rename(id, name);
    } catch (e) {
      _log.warning('naming ride $id failed: $e');
    }
  }

  Future<void> _discard() async {
    if (_real) await _guard(_recorder.discard);
    if (mounted) context.go(Routes.home);
  }

  /// A ride that never got going (indoors, started by mistake) would only
  /// add an empty row to the history.
  Future<void> _nothingRecorded() => showModalBottomSheet<void>(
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
            'Nothing to save yet',
            style: Theme.of(ctx).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'You haven\'t moved far enough for a ride. Under open sky, GPS usually starts within a minute.',
            style: Theme.of(ctx).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xxl),
          PrimaryButton(
            label: 'Keep riding',
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(
            label: 'End without saving',
            onPressed: () {
              Navigator.of(ctx).pop();
              _discard();
            },
          ),
        ],
      ),
    ),
  );

  Future<void> _confirmFinish() async {
    if (_real &&
        ref.read(rideRecorderProvider).distanceM < RideRecord.minDistanceM) {
      return _nothingRecorded();
    }
    _safe = false;
    final sharing = _real && ref.read(shareControllerProvider).sharing;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SingleChildScrollView(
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
              'Finish this ride?',
              style: Theme.of(ctx).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'It\'s saved on this phone and uploads when you\'re online.',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            if (sharing)
              StatefulBuilder(
                builder: (_, redraw) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _safe,
                  onChanged: (v) => redraw(() => _safe = v),
                  title: const Text('Say I reached safely'),
                  subtitle: const Text(
                    'People with your live link see it for 12 hours, without the place.',
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.xxl),
            HoldToConfirmButton(
              label: 'Finish',
              icon: Icons.flag_rounded,
              color: AppColors.text,
              size: 140,
              holdDuration: const Duration(milliseconds: 1200),
              caption: 'Press and hold',
              onConfirmed: () {
                Navigator.of(ctx).pop();
                _finish();
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            // Days of evidence must not hang on one wrong tap.
            if (!ref.read(rideRecorderProvider).isAttempt)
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
    final fresh = rec.hasSignal(now);
    final standing = rec.standsStill(now);
    final battery = ref.watch(batteryProvider).value;
    return LiveRideSnapshot(
      elapsed: !rec.isAttempt && ref.watch(ridePrefsProvider).autoPause
          ? _movingClock(rec, now)
          : rec.elapsedAt(now),
      distanceM: rec.distanceM,
      speedMps: paused || !fresh || standing ? 0 : rec.speedMps,
      avgSpeedMps: rec.avgSpeedMps,
      maxSpeedMps: rec.maxSpeedMps,
      elevationGainM: rec.elevationGainM,
      caloriesKcal: rec.caloriesKcal,
      route: ref.watch(liveRouteProvider),
      lastFix: rec.lastFix,
      gpsAccuracyM: fresh ? rec.lastAccuracyM : null,
      online: ref.watch(networkStatusProvider).value?.online ?? false,
      batteryPct: battery?.percent,
      charging: battery?.charging ?? false,
      pendingPoints: ref.watch(pendingPointCountProvider).value ?? 0,
      lastSync: ref.watch(syncControllerProvider).lastSyncAt,
      groupRiders: ref
          .watch(ridingWithProvider)
          .where((m) => m.isOnline)
          .length,
      paused: paused,
      standing: standing,
    );
  }

  Duration _movingClock(RecorderState rec, DateTime now) {
    final t = rec.movingAt(now);
    // A new ride starts over.
    if (t > _shownMoving || _shownMoving - t > const Duration(seconds: 5)) {
      _shownMoving = t;
    }
    return _shownMoving;
  }

  /// Notes close enough to be on the map now, not the thousands along a
  /// saved journey.
  List<MapNote> _notesAround(GeoPoint? at) => at == null
      ? const []
      : [
          for (final n in ref.watch(roadNotesProvider).value ?? const [])
            if ((n.at.lat - at.lat).abs() < 0.1 &&
                (n.at.lng - at.lng).abs() < 0.1)
              MapNote(
                id: n.id,
                icon: roadNoteIcon(n.kind),
                label: n.kind.label,
                position: n.at,
              ),
        ];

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
          title: 'No ride in progress',
          message: 'Start a ride from the home screen.',
        ),
      );
    }
    final ride = real ? _snapshot(rec, now) : preview!;
    final paused = real ? ride.paused : _previewPaused;
    final elapsed = real ? ride.elapsed : ride.elapsed + _previewExtra;
    final members = real
        ? ref.watch(ridingWithProvider)
        : ref.watch(previewLiveMembersProvider).where((m) => !m.isMe).toList();

    final autoJoined = real ? ref.watch(autoJoinProvider) : null;
    final sharing = ref.watch(shareControllerProvider).sharing;
    final offline =
        real && ref.watch(networkStatusProvider).value?.online == false;
    final options = ref.watch(rideOptionsProvider);
    final follow = real ? ref.watch(routeFollowProvider) : null;
    final stoppedSince = real
        ? ref.watch(rideWatchProvider.select((w) => w.stoppedSince))
        : null;
    final forecast = real ? ref.watch(rideForecastProvider) : null;
    final warning = forecast?.warning(now);
    final note = real ? ref.watch(roadNoteWatchProvider) : null;
    final signal = real ? ref.watch(groupSignalsProvider) : null;
    final myGroups = [
      for (final g in ref.watch(myGroupsProvider).value ?? const <RideGroup>[])
        if (g.isActive) g,
    ];
    final banners = <Widget>[
      if (!real)
        const PreviewBanner(
          message: 'Sample ride, shown in development builds only.',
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
      else if (stoppedSince != null)
        _Notice(
          icon: Icons.help_outline_rounded,
          text:
              'All OK? You stopped at ${Fmt.time(stoppedSince)}. If you need help, use SOS above.',
          action: 'I\'m OK',
          onAction: ref.read(rideWatchProvider.notifier).imOk,
        )
      else if (autoJoined != null)
        _Notice(
          icon: Icons.group_add_rounded,
          text:
              'Riding with "${autoJoined.groupName}". You joined automatically because you\'re on the same route.',
          action: 'Leave',
          onAction: () => _guard(ref.read(autoJoinProvider.notifier).leave),
        )
      else if (rec.phase == RecorderPhase.recording &&
          ride.gpsAccuracyM == null)
        const _Notice(
          icon: Icons.satellite_alt_rounded,
          text: 'Finding GPS. Recording starts with the first good fix.',
        )
      else if (rec.recoveredAt != null &&
          now.difference(rec.recoveredAt!) < const Duration(minutes: 1))
        const _Notice(
          icon: Icons.restore_rounded,
          text: 'Ride recovered after the app closed. Nothing was lost.',
        )
      else if (warning != null)
        _Notice(
          icon: warning == ForecastWarning.battery
              ? Icons.battery_alert_rounded
              : Icons.wb_twilight_rounded,
          text: warning == ForecastWarning.battery
              ? ForecastText.battery(forecast!.forecast!)
              : ForecastText.dark(forecast!.forecast!),
          action: 'OK',
          onAction: () {
            ref.read(rideForecastProvider.notifier).dismiss(warning);
            // The screen is what the warning is about.
            if (warning == ForecastWarning.battery && options.keepScreenOn) {
              ref
                  .read(rideOptionsProvider.notifier)
                  .set(options.copyWith(keepScreenOn: false));
            }
          },
        )
      else if (ride.batteryLow && options.keepScreenOn)
        _Notice(
          icon: Icons.battery_alert_rounded,
          text:
              'Battery at ${ride.batteryPct}%. Letting the screen turn off saves the most; recording goes on.',
          action: 'Let it',
          onAction: () => ref
              .read(rideOptionsProvider.notifier)
              .set(options.copyWith(keepScreenOn: false)),
        )
      else if (offline)
        _Notice(
          icon: Icons.cloud_off_rounded,
          text: sharing
              ? 'No internet. Your ride records on this phone. People following you see it when you reconnect.'
              : 'No internet. Your ride records on this phone and uploads later.',
        ),
      // These are about the road and the group right now, so they don't wait
      // behind the notices above.
      if (signal != null)
        _Notice(
          icon: Icons.campaign_rounded,
          text: signal.text,
          action: 'OK',
          onAction: ref.read(groupSignalsProvider.notifier).seen,
        ),
      if (note?.ahead case final n?)
        _Notice(
          icon: roadNoteIcon(n.kind),
          text:
              '${n.kind.label}, ${Fmt.metres((note!.aheadM / 10).round() * 10)}',
        )
      else if (note?.passed case final n?)
        _Notice(
          icon: roadNoteIcon(n.kind),
          text: '${n.kind.label}: still there?',
          action: 'Yes',
          onAction: () =>
              ref.read(roadNoteWatchProvider.notifier).answer(still: true),
          other: 'No',
          onOther: () =>
              ref.read(roadNoteWatchProvider.notifier).answer(still: false),
        ),
    ];

    // Sideways (a phone in a handlebar mount, or a wide window) the numbers
    // sit beside the map instead of under it.
    final size = MediaQuery.sizeOf(context);
    final sideways = size.width > size.height;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: Flex(
          direction: sideways ? Axis.horizontal : Axis.vertical,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepsiMap(
                    center: ride.position ?? SampleData.cubbonPark,
                    zoom: 15.5,
                    route: ride.route,
                    me: ride.position,
                    follow: true,
                    start: ride.route.start,
                    otherLines: [if (follow != null) follow.route.points],
                    finish: follow?.route.points.last,
                    styleJson: ref.watch(offlineStyleProvider).value,
                    notes: real ? _notesAround(ride.position) : const [],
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
                            colors: [Color(0xB3000000), Color(0x00000000)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    right: !sideways,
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
                              MapButton(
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
                              MapButton(
                                icon: Icons.sos_rounded,
                                tooltip: 'SOS',
                                color: AppColors.danger,
                                onTap: () => context.push(Routes.safety),
                              ),
                            ],
                          ),
                          if (follow != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            _FollowBar(
                              follow: follow,
                              arrivesAt: forecast?.forecast?.arrivesAt,
                              onTap: () => showForecast(context),
                              onStop: ref
                                  .read(routeFollowProvider.notifier)
                                  .stop,
                            ),
                          ],
                          for (final b in banners) ...[
                            const SizedBox(height: AppSpacing.sm),
                            b,
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (real)
                    Positioned(
                      left: AppSpacing.md,
                      bottom: AppSpacing.md,
                      child: Row(
                        children: [
                          MapButton(
                            icon: Icons.add_location_alt_outlined,
                            tooltip: 'Mark something on the road',
                            onTap: () => addRoadNote(context, ref),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          MapButton(
                            icon: Icons.schedule_rounded,
                            tooltip: 'Will I make it?',
                            onTap: () => showForecast(context),
                          ),
                          if (myGroups.isNotEmpty) ...[
                            const SizedBox(width: AppSpacing.sm),
                            MapButton(
                              icon: Icons.campaign_outlined,
                              tooltip: 'Tell your group',
                              onTap: () => showSignals(context, ref, myGroups),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            _RidePanel(
              sideways: sideways,
              ride: ride,
              elapsed: elapsed,
              paused: paused,
              onPause: _togglePause,
              onCheckpoint: rec.isAttempt
                  ? () => addLogEntry(context, ref, rec.rideId!)
                  : null,
              onLog: rec.isAttempt
                  ? () => context.push(Routes.rideLog(rec.rideId!))
                  : null,
              onFinish: _confirmFinish,
              onGroup: real ? _openGroup : () => _openGroup(previewGroupId),
              sharing: sharing,
              onShare: () => shareLiveNow(context, ref),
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
    this.other,
    this.onOther,
    this.danger = false,
  });
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final String? other;
  final VoidCallback? onOther;
  final bool danger;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(AppSpacing.md, 6, 6, 6),
    decoration: BoxDecoration(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(AppSpacing.radius),
    ),
    child: Row(
      children: [
        Icon(icon, size: 18, color: danger ? AppColors.danger : AppColors.text),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.text),
            ),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
        if (other != null) TextButton(onPressed: onOther, child: Text(other!)),
      ],
    ),
  );
}

/// Where the rider is on the route they follow (ADR-030).
class _FollowBar extends StatelessWidget {
  const _FollowBar({
    required this.follow,
    required this.onStop,
    required this.onTap,
    this.arrivesAt,
  });
  final FollowState follow;
  final DateTime? arrivesAt;
  final VoidCallback onTap;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final to = follow.route.destination;
    final away = follow.awayM == null ? null : Fmt.metres(follow.awayM!);
    final off = follow.status == FollowStatus.offRoute;
    final (big, small) = switch (follow.status) {
      FollowStatus.approaching => (
        away == null ? 'Route to $to' : 'Route is $away away',
        away == null ? 'Waiting for GPS' : 'To $to',
      ),
      FollowStatus.onRoute => (
        '${Fmt.km(follow.remainingM)} km to go',
        arrivesAt == null ? 'To $to' : 'To $to, about ${Fmt.time(arrivesAt!)}',
      ),
      FollowStatus.offRoute => ('Off the route', 'It is $away away'),
      FollowStatus.arrived => ('You have arrived', to),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 6, 0, 6),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Row(
        children: [
          Icon(
            off ? Icons.wrong_location_outlined : Icons.route_rounded,
            size: 22,
            color: off ? AppColors.warning : AppColors.text,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    big,
                    style: t.titleSmall?.copyWith(
                      color: off ? AppColors.warning : AppColors.text,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    small,
                    style: t.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Stop following the route',
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: onStop,
          ),
        ],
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
          '${gps.label}${ride.gpsAccuracyM == null ? '' : ', within ${ride.gpsAccuracyM!.round()} metres'}, ${ride.online ? 'online' : 'offline'}, battery ${ride.batteryPct == null ? 'unknown' : '${ride.batteryPct} percent${ride.batteryLow ? ', low' : ''}'}. Tap for details',
      excludeSemantics: true,
      child: Material(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Chip(
                  mark: SignalBars(quality: gps),
                  label: ride.gpsAccuracyM == null
                      ? 'No GPS'
                      : '±${ride.gpsAccuracyM!.round()} m',
                ),
                _Chip(
                  mark: Icon(
                    ride.online
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_rounded,
                    size: 16,
                    color: ride.online ? AppColors.text : AppColors.warning,
                  ),
                  label: ride.online ? 'Online' : 'Offline',
                ),
                if (ride.batteryPct != null)
                  _Chip(
                    mark: Icon(
                      ride.charging
                          ? Icons.battery_charging_full_rounded
                          : ride.batteryLow
                          ? Icons.battery_alert_rounded
                          : Icons.battery_5_bar_rounded,
                      size: 16,
                      color: ride.batteryLow
                          ? AppColors.danger
                          : AppColors.text,
                    ),
                    label: '${ride.batteryPct}%',
                  ),
                if (ride.groupRiders > 0)
                  _Chip(
                    mark: const Icon(
                      Icons.groups_2_rounded,
                      size: 16,
                      color: AppColors.text,
                    ),
                    label: '${ride.groupRiders}',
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
  const _Chip({required this.mark, required this.label});
  final Widget mark;
  final String label;

  @override
  Widget build(BuildContext context) => Flexible(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: AppColors.text, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}

class _RidePanel extends StatelessWidget {
  const _RidePanel({
    required this.sideways,
    required this.ride,
    required this.elapsed,
    required this.paused,
    required this.onPause,
    this.onCheckpoint,
    this.onLog,
    required this.onFinish,
    required this.onGroup,
    required this.sharing,
    required this.onShare,
  });

  final bool sideways;
  final LiveRideSnapshot ride;
  final Duration elapsed;
  final bool paused;
  final VoidCallback onPause;

  /// Record attempts: takes the place of Pause.
  final VoidCallback? onCheckpoint;
  final VoidCallback? onLog;
  final VoidCallback onFinish;
  final VoidCallback onGroup;
  final bool sharing;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    // Very short screens drop the second row of numbers rather than squeeze
    // the map away.
    final short = MediaQuery.sizeOf(context).height < 700;
    final panel = SafeArea(
      top: sideways,
      left: !sideways,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.lg,
          AppSpacing.page,
          AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SlashMark(
                  color: paused || ride.standing
                      ? AppColors.textMuted
                      : AppColors.flame,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    paused
                        ? 'PAUSED'
                        : ride.standing
                        ? 'STANDING STILL'
                        : 'RECORDING',
                    style: t.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  Fmt.duration(elapsed),
                  semanticsLabel: 'Time ${Fmt.duration(elapsed)}',
                  style: AppTypography.metricM,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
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
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  flex: 3,
                  child: MetricTile(
                    label: 'Distance',
                    value: Fmt.km(ride.distanceM, decimals: 2),
                    unit: 'km',
                  ),
                ),
              ],
            ),
            if (!short) ...[
              const SizedBox(height: AppSpacing.lg),
              const Divider(),
              const SizedBox(height: AppSpacing.lg),
              MetricRow(
                children: [
                  MetricTile(
                    label: 'Average',
                    value: Fmt.kmh(ride.avgSpeedMps),
                    size: MetricSize.small,
                  ),
                  MetricTile(
                    label: 'Fastest',
                    value: Fmt.kmh(ride.maxSpeedMps),
                    size: MetricSize.small,
                  ),
                  MetricTile(
                    label: 'Climbed',
                    value: '${ride.elevationGainM.round()}',
                    unit: 'm',
                    size: MetricSize.small,
                  ),
                  if (ride.caloriesKcal != null)
                    MetricTile(
                      label: 'Calories',
                      value: '${ride.caloriesKcal}',
                      size: MetricSize.small,
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: PrimaryButton(
                    label: paused
                        ? 'Resume'
                        : onCheckpoint != null
                        ? 'Checkpoint'
                        : 'Pause',
                    height: AppSpacing.rideControl,
                    onPressed: paused ? onPause : onCheckpoint ?? onPause,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  flex: 2,
                  child: SecondaryButton(
                    label: 'Finish',
                    height: AppSpacing.rideControl,
                    onPressed: onFinish,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                if (onLog != null)
                  Expanded(
                    child: TextButton(
                      onPressed: onLog,
                      child: const Text('Log'),
                    ),
                  ),
                Expanded(
                  child: TextButton(
                    onPressed: onGroup,
                    child: const Text('Group'),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: onShare,
                    child: sharing
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SlashMark(height: 12),
                              SizedBox(width: AppSpacing.sm),
                              Flexible(child: Text('Sharing live')),
                            ],
                          )
                        : const Text('Share live'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (!sideways) return panel;
    return SizedBox(
      width: 380,
      child: Center(child: SingleChildScrollView(child: panel)),
    );
  }
}
