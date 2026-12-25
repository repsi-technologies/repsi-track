import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/geo_point.dart';
import '../domain/journey.dart';
import '../domain/ride_weather.dart';

const _timeout = Duration(seconds: 25);

List<GeoPoint> _coords(Object? raw) => [
  for (final c in (raw as List<dynamic>? ?? const []))
    GeoPoint(
      ((c as List<dynamic>)[1] as num).toDouble(),
      (c[0] as num).toDouble(),
    ),
];

List<List<double>> _toCoords(List<GeoPoint> pts) => [
  for (final p in pts) [p.lng, p.lat],
];

/// Place search and cycling routes through our `route-plan` Edge Function,
/// which asks OpenStreetMap's public services, caches the answers and
/// keeps to their limits (ADR-027). The app never calls them directly, so
/// the provider can change without an app update.
class RoutePlannerApi {
  RoutePlannerApi(this._client);
  final SupabaseClient _client;

  Future<Map<String, dynamic>> _call(Map<String, Object?> body) async {
    final Object? data;
    try {
      final res = await _client.functions
          .invoke('route-plan', body: body)
          .timeout(_timeout);
      data = res.data;
    } on FunctionException catch (e) {
      // Non-2xx answers arrive as an exception; the code is in the body.
      final d = e.details;
      final err = d is Map ? d['error'] : null;
      throw RoutePlanException(
        err is Map ? err['code'] as String? ?? 'upstream' : 'upstream',
      );
    }
    if (data is! Map<String, dynamic>) {
      throw const RoutePlanException('bad_reply');
    }
    if (data['error'] != null) {
      throw RoutePlanException(
        (data['error'] as Map<String, dynamic>)['code'] as String? ?? 'error',
      );
    }
    return data;
  }

  /// Up to five places for [query]. Called when the rider submits, never
  /// while typing (Nominatim forbids autocomplete).
  Future<List<GeoPlace>> search(String query) async {
    final data = await _call({'action': 'search', 'q': query.trim()});
    return [
      for (final p in data['places'] as List<dynamic>? ?? const [])
        GeoPlace(
          label: (p as Map<String, dynamic>)['label'] as String,
          point: GeoPoint(
            (p['lat'] as num).toDouble(),
            (p['lng'] as num).toDouble(),
          ),
        ),
    ];
  }

  /// Up to three cycling routes from [from] to [to], shortest first.
  Future<List<PlannedRoute>> routes(GeoPoint from, GeoPoint to) async {
    final data = await _call({
      'action': 'route',
      'from': {'lat': from.lat, 'lng': from.lng},
      'to': {'lat': to.lat, 'lng': to.lng},
    });
    return [
      for (final r in data['routes'] as List<dynamic>? ?? const [])
        PlannedRoute(
          points: _coords((r as Map<String, dynamic>)['coordinates']),
          distanceM: (r['distance_m'] as num).toDouble(),
          durationS: (r['duration_s'] as num?)?.toDouble() ?? 0,
        ),
    ]..sort((a, b) => a.distanceM.compareTo(b.distanceM));
  }

  /// The next 24 hours at each of up to five places. Rounded to 0.1° (about
  /// 11 km) before it leaves the phone: the forecast is no better for a finer
  /// place, and nobody learns where the rider is.
  Future<List<List<WeatherHour>>> weather(List<GeoPoint> places) async {
    double rough(double v) => (v * 10).round() / 10;
    final asked = <GeoPoint>[];
    final of = <int>[];
    for (final p in places) {
      final r = GeoPoint(rough(p.lat), rough(p.lng));
      if (!asked.contains(r)) asked.add(r);
      of.add(asked.indexOf(r));
    }
    final data = await _call({
      'action': 'weather',
      'points': [
        for (final p in asked) {'lat': p.lat, 'lng': p.lng},
      ],
    });
    final answers = data['points'] as List<dynamic>? ?? const [];
    if (answers.length != asked.length) {
      throw const RoutePlanException('bad_reply');
    }
    final hours = [
      for (final a in answers)
        [
          for (final h
              in (a as Map<String, dynamic>)['hours'] as List<dynamic>? ??
                  const [])
            WeatherHour.fromJson(h as Map<String, dynamic>),
        ],
    ];
    return [for (final i in of) hours[i]];
  }
}

class RoutePlanException implements Exception {
  const RoutePlanException(this.code);
  final String code;

  String get message => switch (code) {
    'rate_limited' => 'Too many searches just now. Try again in a minute.',
    'not_found' => 'No place or route found.',
    'too_far' => 'That is further than the planner goes (2,500 km).',
    'disabled' => 'Route planning isn\'t switched on for this server yet.',
    _ => 'Couldn\'t reach the route planner. Check your connection.',
  };

  @override
  String toString() => 'RoutePlanException($code)';
}

/// The popular-routes layer (`popular_cells`, docs/06).
class PopularRoutesRepository {
  PopularRoutesRepository(this._client);
  final SupabaseClient _client;

  /// Cells in the box, and their size in degrees.
  Future<({List<PopularCell> cells, double cellDeg})> cells({
    required double south,
    required double west,
    required double north,
    required double east,
  }) async {
    final res = await _client
        .rpc<dynamic>(
          'popular_cells',
          params: {
            'p_south': south,
            'p_west': west,
            'p_north': north,
            'p_east': east,
          },
        )
        .timeout(_timeout);
    final m = res as Map<String, dynamic>;
    return (
      cellDeg: (m['cell_deg'] as num).toDouble(),
      cells: [
        for (final c in m['cells'] as List<dynamic>? ?? const [])
          PopularCell(
            center: GeoPoint(
              ((c as Map<String, dynamic>)['lat'] as num).toDouble(),
              (c['lng'] as num).toDouble(),
            ),
            riders: (c['riders'] as num).toInt(),
          ),
      ],
    );
  }
}

/// A rider's progress on a group journey (`journey_progress`).
class JourneyMemberProgress {
  const JourneyMemberProgress({
    required this.userId,
    required this.name,
    required this.riddenM,
    required this.isMe,
  });
  final String userId;
  final String name;
  final double riddenM;
  final bool isMe;
}

/// Journeys on the server (`journeys`, owner or group members; ADR-027).
class JourneyRepository {
  JourneyRepository(this._client);
  final SupabaseClient _client;

  static const _cols =
      'id, user_id, group_id, name, from_label, from_lat, from_lng, to_label, '
      'to_lat, to_lng, route_coords, distance_m, starts_on, finish_by, '
      'cycling_groups(name)';

  Future<List<Journey>> list() async {
    final rows = await _client
        .from('journeys')
        .select(_cols)
        .eq('status', 'active')
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return [for (final r in rows) fromRow(r)];
  }

  Future<void> save(Journey j) =>
      _client.from('journeys').upsert(toRow(j)).timeout(_timeout);

  static Map<String, Object?> toRow(Journey j) => {
    'id': j.id,
    'group_id': j.groupId,
    'name': j.name,
    'from_label': j.from.label,
    'from_lat': j.from.point.lat,
    'from_lng': j.from.point.lng,
    'to_label': j.to.label,
    'to_lat': j.to.point.lat,
    'to_lng': j.to.point.lng,
    'route_coords': _toCoords(j.route),
    'distance_m': j.distanceM,
    'starts_on': _day(j.startsOn),
    'finish_by': _day(j.finishBy),
  };

  /// Ends a journey for good (it leaves the list; rides stay).
  Future<void> end(String id) => _client
      .from('journeys')
      .update({'status': 'ended'})
      .eq('id', id)
      .timeout(_timeout);

  Future<List<JourneyMemberProgress>> progress(String id) async {
    final res = await _client
        .rpc<dynamic>('journey_progress', params: {'p_journey_id': id})
        .timeout(_timeout);
    return [
      for (final r in (res as List<dynamic>? ?? const []))
        JourneyMemberProgress(
          userId: (r as Map<String, dynamic>)['user_id'] as String,
          name: r['name'] as String? ?? 'Rider',
          riddenM: (r['ridden_m'] as num?)?.toDouble() ?? 0,
          isMe: r['is_me'] as bool? ?? false,
        ),
    ];
  }

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Journey fromRow(Map<String, dynamic> r) {
    final group = r['cycling_groups'];
    return Journey(
      id: r['id'] as String,
      ownerId: r['user_id'] as String?,
      name: r['name'] as String,
      from: GeoPlace(
        label: r['from_label'] as String,
        point: GeoPoint(
          (r['from_lat'] as num).toDouble(),
          (r['from_lng'] as num).toDouble(),
        ),
      ),
      to: GeoPlace(
        label: r['to_label'] as String,
        point: GeoPoint(
          (r['to_lat'] as num).toDouble(),
          (r['to_lng'] as num).toDouble(),
        ),
      ),
      route: _coords(r['route_coords']),
      distanceM: (r['distance_m'] as num).toDouble(),
      startsOn: DateTime.parse(r['starts_on'] as String),
      finishBy: DateTime.parse(r['finish_by'] as String),
      groupId: r['group_id'] as String?,
      groupName: group is Map<String, dynamic>
          ? group['name'] as String?
          : null,
    );
  }
}
