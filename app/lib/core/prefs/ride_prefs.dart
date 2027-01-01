import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _log = Logger('prefs');

/// Choices kept on this phone between rides.
class RidePrefs {
  const RidePrefs({
    this.autoPause = true,
    this.weeklyGoalKm,
    this.voiceEveryKm,
    this.longStopMin = 20,
    this.crashCheck = false,
    this.spokenWarnings = true,
  });

  factory RidePrefs.fromJson(Map<String, dynamic> j) => RidePrefs(
    autoPause: j['auto_pause'] as bool? ?? true,
    weeklyGoalKm: (j['weekly_goal_km'] as num?)?.toInt(),
    voiceEveryKm: (j['voice_every_km'] as num?)?.toInt(),
    longStopMin: j.containsKey('long_stop_min')
        ? (j['long_stop_min'] as num?)?.toInt()
        : 20,
    crashCheck: j['crash_check'] as bool? ?? false,
    spokenWarnings: j['spoken_warnings'] as bool? ?? true,
  );

  /// The ride clock stops while the rider stands still.
  final bool autoPause;

  /// Null: no goal.
  final int? weeklyGoalKm;

  /// Speaks the numbers every so many kilometres. Null: silent.
  final int? voiceEveryKm;

  /// Asks "all OK?" after standing still this long. Null: never.
  final int? longStopMin;

  /// Watches for a hard knock followed by standing still. Off by default.
  final bool crashCheck;

  /// Says warnings out loud: battery and daylight, notes on the road, signals
  /// from the group. Off: they only show, with a buzz or a notification.
  final bool spokenWarnings;

  Map<String, Object?> toJson() => {
    'auto_pause': autoPause,
    'weekly_goal_km': weeklyGoalKm,
    'voice_every_km': voiceEveryKm,
    'long_stop_min': longStopMin,
    'crash_check': crashCheck,
    'spoken_warnings': spokenWarnings,
  };

  RidePrefs copyWith({
    bool? autoPause,
    int? Function()? weeklyGoalKm,
    int? Function()? voiceEveryKm,
    int? Function()? longStopMin,
    bool? crashCheck,
    bool? spokenWarnings,
  }) => RidePrefs(
    autoPause: autoPause ?? this.autoPause,
    weeklyGoalKm: weeklyGoalKm == null ? this.weeklyGoalKm : weeklyGoalKm(),
    voiceEveryKm: voiceEveryKm == null ? this.voiceEveryKm : voiceEveryKm(),
    longStopMin: longStopMin == null ? this.longStopMin : longStopMin(),
    crashCheck: crashCheck ?? this.crashCheck,
    spokenWarnings: spokenWarnings ?? this.spokenWarnings,
  );
}

final ridePrefsProvider = NotifierProvider<RidePrefsNotifier, RidePrefs>(
  RidePrefsNotifier.new,
);

class RidePrefsNotifier extends Notifier<RidePrefs> {
  static const _key = 'ride_prefs';

  @override
  RidePrefs build() {
    _load();
    return const RidePrefs();
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (saved == null || !ref.mounted) return;
      state = RidePrefs.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } catch (e) {
      _log.info('not loaded: $e');
    }
  }

  Future<void> set(RidePrefs p) async {
    state = p;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(p.toJson()));
    } catch (e) {
      _log.info('not saved: $e');
    }
  }
}
