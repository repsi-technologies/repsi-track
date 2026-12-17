import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/db/app_database.dart';
import '../../../core/di/providers.dart';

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
  const PreflightResult(this.checks, {this.accuracyM});
  final List<PreflightCheck> checks;
  final double? accuracyM;
  bool get canStart =>
      !checks.any((c) => c.blocking && c.state == CheckState.fail);
}

/// Real device checks before a ride (docs/01 FR-6).
final preflightProvider = FutureProvider.autoDispose<PreflightResult>((
  ref,
) async {
  final checks = <PreflightCheck>[];
  double? accuracy;

  final perm = await Permission.locationWhenInUse.status;
  final permOk = perm.isGranted;
  checks.add(
    PreflightCheck(
      'Location permission',
      permOk ? 'Allowed while riding' : 'Needed to record your route',
      permOk ? CheckState.ok : CheckState.fail,
      blocking: true,
    ),
  );

  final services = await Geolocator.isLocationServiceEnabled();
  checks.add(
    PreflightCheck(
      'Location services',
      services ? 'On' : 'Turn on location in quick settings',
      services ? CheckState.ok : CheckState.fail,
      blocking: true,
    ),
  );

  if (permOk && services) {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 12),
        ),
      );
      accuracy = p.accuracy;
      final good = p.accuracy <= 30;
      checks.add(
        PreflightCheck(
          'GPS signal',
          '±${p.accuracy.round()} m${good ? '' : ' — move to open sky for a better fix'}',
          good ? CheckState.ok : CheckState.warn,
        ),
      );
    } catch (_) {
      checks.add(
        const PreflightCheck(
          'GPS signal',
          'Still searching — you can start anyway',
          CheckState.warn,
        ),
      );
    }
  } else {
    checks.add(
      const PreflightCheck(
        'GPS signal',
        'Waiting for location access',
        CheckState.warn,
      ),
    );
  }

  final net = await Connectivity().checkConnectivity();
  final online = net.any((r) => r != ConnectivityResult.none);
  final kind = net.contains(ConnectivityResult.wifi)
      ? 'Wi-Fi'
      : net.contains(ConnectivityResult.mobile)
      ? 'Mobile data'
      : 'No connection';
  checks.add(
    PreflightCheck(
      'Internet',
      online
          ? '$kind — live sharing on'
          : 'Offline — ride records and syncs later',
      online ? CheckState.ok : CheckState.warn,
    ),
  );

  try {
    final level = await Battery().batteryLevel;
    checks.add(
      PreflightCheck(
        'Battery',
        '$level%${level < 15 ? ' — consider charging' : ''}',
        level < 15 ? CheckState.warn : CheckState.ok,
      ),
    );
  } catch (_) {
    // Some emulators don't report battery.
  }

  final active = kIsWeb
      ? const <LocalRide>[]
      : await ref.read(appDatabaseProvider).unfinishedRides();
  checks.add(
    PreflightCheck(
      'Active ride',
      active.isEmpty
          ? 'None — ready to start'
          : 'Finish or discard your current ride first',
      active.isEmpty ? CheckState.ok : CheckState.fail,
      blocking: true,
    ),
  );

  return PreflightResult(checks, accuracyM: accuracy);
});

/// Toggles chosen on the start screen for the next ride.
class RideOptions {
  const RideOptions({
    this.discovery = false,
    this.shareLink = false,
    this.keepScreenOn = true,
  });
  final bool discovery;
  final bool shareLink;
  final bool keepScreenOn;
  RideOptions copyWith({
    bool? discovery,
    bool? shareLink,
    bool? keepScreenOn,
  }) => RideOptions(
    discovery: discovery ?? this.discovery,
    shareLink: shareLink ?? this.shareLink,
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
