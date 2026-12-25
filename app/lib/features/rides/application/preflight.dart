import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../tracking/application/location_access_providers.dart';
import '../../tracking/domain/location_access.dart';
import '../domain/ride_models.dart';
import 'background_access.dart';

enum CheckState { ok, warn, fail }

class PreflightCheck {
  const PreflightCheck(
    this.title,
    this.detail,
    this.state, {
    this.blocking = false,
  });
  final String title;
  final String detail;
  final CheckState state;

  /// Blocking failures disable Start (FR-6). Network is never blocking.
  final bool blocking;
}

class PreflightResult {
  const PreflightResult(
    this.checks, {
    this.accuracyM,
    this.position,
    this.locationAccess = LocationAccess.granted,
    this.backgroundRestricted = false,
  });
  final List<PreflightCheck> checks;
  final double? accuracyM;

  /// Where the rider is, to show the surroundings before the ride.
  final GeoPoint? position;
  final LocationAccess locationAccess;

  /// Android may stop the recording to save battery.
  final bool backgroundRestricted;
  bool get canStart =>
      !checks.any((c) => c.blocking && c.state == CheckState.fail);
}

/// Real device checks before a ride (docs/01 FR-6). Every check is guarded on
/// its own, so one unsupported sensor (web, desktop) never hides the others.
final preflightProvider = FutureProvider.autoDispose<PreflightResult>((
  ref,
) async {
  final checks = <PreflightCheck>[];
  final loc = ref.read(locationAccessServiceProvider);
  double? accuracy;
  GeoPoint? position;

  final access = await loc.check();
  final permOk = access == LocationAccess.granted;
  checks.add(
    PreflightCheck(
      'Location permission',
      switch (access) {
        LocationAccess.granted => 'Allowed while riding',
        LocationAccess.denied => 'Needed to record your route',
        LocationAccess.blocked =>
          kIsWeb
              ? 'Blocked. Allow location for this site in your browser'
              : 'Blocked. Allow location in Settings',
        LocationAccess.unsupported => 'Not available on this device',
      },
      permOk ? CheckState.ok : CheckState.fail,
      blocking: true,
    ),
  );

  final services = access == LocationAccess.unsupported
      ? null
      : await loc.servicesEnabled();
  if (services != null) {
    checks.add(
      PreflightCheck(
        'Location services',
        services
            ? 'On'
            : kIsWeb
            ? 'Location is off on this device'
            : 'Turn on location in quick settings',
        services ? CheckState.ok : CheckState.fail,
        blocking: true,
      ),
    );
  }

  if (permOk && services != false) {
    try {
      final p = await loc.currentPosition(const Duration(seconds: 12));
      accuracy = p.accuracyM;
      position = GeoPoint(p.lat, p.lng);
      final good = p.accuracyM <= 25;
      final approximate = !good && await loc.precise() == false;
      checks.add(
        PreflightCheck(
          'GPS signal',
          'Within ${p.accuracyM.round()} m${good
              ? ''
              : approximate
              ? '. Only approximate location is allowed. Turn on Precise location for REPSI TRACK in Settings'
              : (kIsWeb ? '. Too rough to record. Go outside, and allow Precise Location for your browser' : '. Move to open sky for a better fix')}',
          good ? CheckState.ok : CheckState.warn,
        ),
      );
    } catch (_) {
      checks.add(
        const PreflightCheck(
          'GPS signal',
          'Still searching. You can start anyway',
          CheckState.warn,
        ),
      );
    }
  } else if (access != LocationAccess.unsupported) {
    checks.add(
      const PreflightCheck(
        'GPS signal',
        'Waiting for location access',
        CheckState.warn,
      ),
    );
  }

  // Android only; other platforms report unsupported and get no row.
  final notifications = await ref
      .read(notificationAccessServiceProvider)
      .check();
  if (notifications != LocationAccess.unsupported) {
    checks.add(
      PreflightCheck(
        'Ride notification',
        switch (notifications) {
          LocationAccess.granted => 'Shows while you ride, even when locked',
          LocationAccess.blocked => 'Off. Recording still works; allow notifications in Settings to see it',
          _ => "Off. You'll be asked when you start",
        },
        notifications == LocationAccess.granted
            ? CheckState.ok
            : CheckState.warn,
      ),
    );
  }

  final unrestricted = await ref.read(backgroundAccessProvider).unrestricted();
  if (unrestricted != null) {
    checks.add(
      PreflightCheck(
        'Background recording',
        unrestricted ? 'Not limited by battery saving' : 'Battery saving may stop a long ride. In the settings, tap Battery, then Unrestricted',
        unrestricted ? CheckState.ok : CheckState.warn,
      ),
    );
  }

  try {
    final net = await Connectivity().checkConnectivity();
    final online = net.any((r) => r != ConnectivityResult.none);
    final kind = net.contains(ConnectivityResult.wifi)
        ? 'Wi-Fi'
        : net.contains(ConnectivityResult.mobile)
        ? 'Mobile data'
        : net.contains(ConnectivityResult.ethernet)
        ? 'Ethernet'
        : online
        ? 'Online'
        : 'No connection';
    checks.add(
      PreflightCheck(
        'Internet',
        online
            ? '$kind. Your ride uploads as you go'
            : 'Offline. Your ride records and uploads later',
        online ? CheckState.ok : CheckState.warn,
      ),
    );
  } catch (_) {
    // Connectivity isn't reported on every platform; never blocking.
  }

  try {
    final level = await Battery().batteryLevel;
    checks.add(
      PreflightCheck(
        'Battery',
        '$level%${level <= LiveRideSnapshot.lowBatteryPct ? '. Low for a longer ride, charge first if you can' : ''}',
        level <= LiveRideSnapshot.lowBatteryPct
            ? CheckState.warn
            : CheckState.ok,
      ),
    );
  } catch (_) {
    // Desktops and some emulators don't report battery.
  }

  try {
    final active = await ref.read(appDatabaseProvider).unfinishedRides();
    checks.add(
      PreflightCheck(
        'Active ride',
        active.isEmpty ? 'None' : 'Finish or discard your current ride first',
        active.isEmpty ? CheckState.ok : CheckState.fail,
        blocking: true,
      ),
    );
  } catch (_) {
    // Local database unavailable — nothing to resume.
  }

  return PreflightResult(
    checks,
    accuracyM: accuracy,
    position: position,
    locationAccess: access,
    backgroundRestricted: unrestricted == false,
  );
});

/// Toggles chosen on the start screen for the next ride.
class RideOptions {
  const RideOptions({
    this.discovery = false,
    this.keepScreenOn = true,
    this.attempt,
    this.bikeId,
    this.journeyId,
  });
  final bool discovery;

  /// The journey whose route this ride follows; null for none.
  final String? journeyId;

  /// The bike picked for this ride; null = the default bike. `''` = none.
  final String? bikeId;
  final bool keepScreenOn;

  /// Name of a record attempt; null for an ordinary ride.
  final String? attempt;

  RideOptions copyWith({
    bool? discovery,
    bool? keepScreenOn,
    String? Function()? attempt,
    String? Function()? bikeId,
    String? Function()? journeyId,
  }) => RideOptions(
    journeyId: journeyId == null ? this.journeyId : journeyId(),
    attempt: attempt == null ? this.attempt : attempt(),
    bikeId: bikeId == null ? this.bikeId : bikeId(),
    discovery: discovery ?? this.discovery,
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
  );
}

class RideOptionsNotifier extends Notifier<RideOptions> {
  @override
  RideOptions build() => const RideOptions();
  void set(RideOptions o) => state = o;
}

final rideOptionsProvider = NotifierProvider<RideOptionsNotifier, RideOptions>(
  RideOptionsNotifier.new,
);

/// Re-exported for screens that only need the type.
typedef LocalRideRow = LocalRide;
