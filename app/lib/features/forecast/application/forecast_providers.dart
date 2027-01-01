import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../rides/application/device_status.dart';
import '../../routes/application/route_follow.dart';
import '../../routes/domain/route_follower.dart';
import '../../safety/application/ride_warner.dart';
import '../../safety/data/ride_alerts.dart';
import '../../tracking/application/tracking_providers.dart';
import '../domain/battery_drain.dart';
import '../domain/forecast_text.dart';
import '../domain/ride_forecast.dart';
import '../domain/sun.dart';

enum ForecastWarning { battery, dark }

class ForecastState {
  const ForecastState({this.forecast, this.dismissed = const {}});

  /// Null without a ride.
  final RideForecast? forecast;
  final Set<ForecastWarning> dismissed;

  /// What the rider should act on now, the battery first: without the phone
  /// there is no route and no call for help.
  ForecastWarning? warning(DateTime now) {
    final f = forecast;
    if (f == null) return null;
    if (f.batteryShort(now) && !dismissed.contains(ForecastWarning.battery)) {
      return ForecastWarning.battery;
    }
    if (f.dark(now) && !dismissed.contains(ForecastWarning.dark)) {
      return ForecastWarning.dark;
    }
    return null;
  }
}

/// "Will I make it?" for the ride in progress, looked at every minute, also
/// with the screen off and without internet (ADR-036).
final rideForecastProvider = NotifierProvider<RideForecaster, ForecastState>(
  RideForecaster.new,
);

class RideForecaster extends Notifier<ForecastState> {
  static const every = Duration(minutes: 1);

  BatteryDrain _drain = BatteryDrain();
  BatteryStatus? _battery;
  final _warned = <ForecastWarning>{};

  @override
  ForecastState build() {
    _drain = BatteryDrain();
    _battery = null;
    _warned.clear();
    final ride = ref.watch(rideRecorderProvider.select((r) => r.rideId));
    if (ride == null) return const ForecastState();
    ref.listen(batteryProvider, (_, next) {
      final b = next.value;
      if (b == null) return;
      _battery = b;
      _drain.add(ref.read(clockProvider)(), b.percent, charging: b.charging);
      _look();
    });
    ref.listen(routeFollowProvider.select((f) => (f?.route, f?.status)), (
      _,
      _,
    ) {
      _look();
    });
    final timer = Timer.periodic(every, (_) => _look());
    ref.onDispose(timer.cancel);
    Future.microtask(_look);
    return const ForecastState();
  }

  void dismiss(ForecastWarning w) => state = ForecastState(
    forecast: state.forecast,
    dismissed: {...state.dismissed, w},
  );

  void _look() {
    if (!ref.mounted) return;
    final ride = ref.read(rideRecorderProvider);
    if (!ride.active || ride.stale) return;
    final now = ref.read(clockProvider)();
    final follow = ref.read(routeFollowProvider);
    final at = ride.lastFix;
    final f = RideForecast.from(
      now: now,
      distanceM: ride.distanceM,
      elapsed: now.difference(ride.startedAt!),
      avgMovingMps: ride.avgSpeedMps,
      remainingM: remainingOf(follow),
      destination: follow?.route.destination,
      sunsetAt: at == null ? null : nextSunset(GeoPoint(at.lat, at.lng), now),
      batteryEndsAt: _drain.emptyAt(now),
      batteryPercent: _battery?.percent,
      charging: _battery?.charging ?? false,
    );
    state = ForecastState(forecast: f, dismissed: state.dismissed);
    _warn(f, now);
  }

  /// Once each per ride: a guess that moves around its limit must not nag.
  void _warn(RideForecast f, DateTime now) {
    final w = state.warning(now);
    if (w == null || !_warned.add(w)) return;
    ref
        .read(rideWarnerProvider)
        .warn(
          RideAlert.forecast,
          title: switch (w) {
            ForecastWarning.battery => 'Your phone won\'t last',
            ForecastWarning.dark => 'You arrive after dark',
          },
          body: switch (w) {
            ForecastWarning.battery => ForecastText.battery(f),
            ForecastWarning.dark => ForecastText.dark(f),
          },
          aloud: switch (w) {
            ForecastWarning.battery => ForecastText.batteryAloud(f),
            ForecastWarning.dark => ForecastText.darkAloud(f, now),
          },
        );
  }

  /// Metres to the destination, with the way back to the route when the rider
  /// is off it.
  static double? remainingOf(FollowState? f) => switch (f?.status) {
    null || FollowStatus.arrived => null,
    FollowStatus.onRoute => f!.remainingM,
    FollowStatus.approaching ||
    FollowStatus.offRoute => f!.awayM == null ? null : f.remainingM + f.awayM!,
  };
}
