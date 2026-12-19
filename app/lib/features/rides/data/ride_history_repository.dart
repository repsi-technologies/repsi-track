import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/geo_point.dart';
import '../../../core/models/route_line.dart';
import '../domain/ride_models.dart';
import 'local_ride_mapper.dart';

/// Finished rides stored on the server (`my_ride_history`, docs/06), for
/// rides this phone doesn't have: reinstall, second phone.
class RideHistoryRepository {
  RideHistoryRepository(this._client);
  final SupabaseClient _client;

  Future<List<RideRecord>> fetch({int limit = 100}) async {
    final rows = await _client
        .rpc<List<dynamic>>('my_ride_history', params: {'p_limit': limit})
        .timeout(const Duration(seconds: 20));
    return [for (final r in rows) rideRecordFromRow(r as Map<String, dynamic>)];
  }

  static RideRecord rideRecordFromRow(Map<String, dynamic> r) {
    final started = DateTime.parse(r['started_at'] as String).toUtc();
    double d(String k) => (r[k] as num?)?.toDouble() ?? 0;
    return RideRecord(
      id: r['id'] as String,
      title: rideTitle(started.toLocal()),
      startedAt: started,
      distanceM: d('distance_m'),
      movingTime: Duration(seconds: (r['moving_time_s'] as num?)?.toInt() ?? 0),
      elapsedTime: Duration(
        seconds: (r['elapsed_time_s'] as num?)?.toInt() ?? 0,
      ),
      avgSpeedMps: d('avg_speed_mps'),
      maxSpeedMps: d('max_speed_mps'),
      elevationGainM: d('elevation_gain_m'),
      elevationLossM: d('elevation_loss_m'),
      caloriesKcal: (r['calories_kcal'] as num?)?.toInt(),
      route: RouteLine.through(routeFromGeoJson(r['route_geojson'] as String?)),
    );
  }

  /// GeoJSON LineString (lng, lat order) → points.
  static List<GeoPoint> routeFromGeoJson(String? json) {
    if (json == null) return const [];
    final g = jsonDecode(json) as Map<String, dynamic>;
    if (g['type'] != 'LineString') return const [];
    return [
      for (final c in g['coordinates'] as List<dynamic>)
        GeoPoint(
          ((c as List<dynamic>)[1] as num).toDouble(),
          (c[0] as num).toDouble(),
        ),
    ];
  }
}
