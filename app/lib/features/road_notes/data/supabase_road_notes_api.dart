import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/geo_point.dart';
import '../domain/road_note.dart';

/// [RoadNotesApi] over the `add_road_notes`, `answer_road_note` and
/// `road_notes_near` Postgres functions (docs/06).
class SupabaseRoadNotesApi implements RoadNotesApi {
  SupabaseRoadNotesApi(this._client, this._now);
  final SupabaseClient _client;
  final DateTime Function() _now;

  static const _timeout = Duration(seconds: 20);

  @override
  Future<({Set<String> handled, Set<String> known})> add(
    List<RoadNote> notes,
  ) async {
    final res = await _client
        .rpc<dynamic>(
          'add_road_notes',
          params: {
            'p_notes': [
              for (final n in notes)
                {
                  'id': n.id,
                  'kind': n.kind.wire,
                  'lat': n.at.lat,
                  'lng': n.at.lng,
                  't': n.notedAt.toUtc().toIso8601String(),
                },
            ],
          },
        )
        .timeout(_timeout);
    final m = res as Map<String, dynamic>;
    Set<String> ids(String key) => {
      for (final id in m[key] as List<dynamic>? ?? const []) id as String,
    };
    return (handled: ids('handled'), known: ids('known'));
  }

  @override
  Future<void> answer(String id, {required bool still}) => _client
      .rpc<void>('answer_road_note', params: {'p_id': id, 'p_still': still})
      .timeout(_timeout);

  @override
  Future<List<RoadNote>> near(
    List<GeoPoint> line, {
    required int withinM,
  }) async {
    final res = await _client
        .rpc<dynamic>(
          'road_notes_near',
          params: {
            'p_line': [
              for (final p in line) [p.lat, p.lng],
            ],
            'p_within_m': withinM,
          },
        )
        .timeout(_timeout);
    final now = _now();
    return [
      for (final r in res as List<dynamic>? ?? const [])
        ?parse(r as Map<String, dynamic>, now),
    ];
  }

  /// Null for a kind this version of the app doesn't know.
  static RoadNote? parse(Map<String, dynamic> m, DateTime now) {
    final kind = RoadNoteKind.fromWire(m['kind'] as String?);
    if (kind == null) return null;
    return RoadNote(
      id: m['id'] as String,
      kind: kind,
      at: GeoPoint((m['lat'] as num).toDouble(), (m['lng'] as num).toDouble()),
      // Whole days only: the exact time would say when someone was there.
      notedAt: now.subtract(Duration(days: (m['days_ago'] as num).toInt())),
      expiresAt: now.add(Duration(days: (m['days_left'] as num).toInt())),
      mine: m['mine'] as bool? ?? false,
    );
  }
}
