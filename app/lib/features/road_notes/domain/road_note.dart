import '../../../core/models/geo_point.dart';

/// Something on the road worth telling the next rider (ADR-037). Fixed kinds
/// only: no free text, so there is nothing to misuse or to translate.
enum RoadNoteKind {
  dogs('dogs', 'Dogs', Duration(days: 60)),
  badRoad('bad_road', 'Broken road', Duration(days: 120)),
  water('water', 'Drinking water', Duration(days: 365)),
  puncture('puncture', 'Puncture shop', Duration(days: 365));

  const RoadNoteKind(this.wire, this.label, this.life);

  /// The name on the server.
  final String wire;
  final String label;

  /// How long a note stays when nobody confirms it. The server decides; this
  /// is for notes it hasn't seen yet.
  final Duration life;

  /// A place to use, not one to be careful at.
  bool get helps => this == water || this == puncture;

  static RoadNoteKind? fromWire(String? s) {
    for (final k in values) {
      if (k.wire == s) return k;
    }
    return null;
  }
}

/// What the rider did with a note that the server must still hear about.
enum RoadNoteChange { add, remove, still, gone }

class RoadNote {
  const RoadNote({
    required this.id,
    required this.kind,
    required this.at,
    required this.notedAt,
    required this.expiresAt,
    this.mine = false,
    this.change,
  });

  final String id;
  final RoadNoteKind kind;
  final GeoPoint at;
  final DateTime notedAt;
  final DateTime expiresAt;
  final bool mine;
  final RoadNoteChange? change;
}

/// The server's side of road notes. Every call may safely be repeated.
abstract interface class RoadNotesApi {
  /// Ids the server now has, or will never take (`handled`), and the part of
  /// those another rider had noted already (`known`).
  Future<({Set<String> handled, Set<String> known})> add(List<RoadNote> notes);

  /// [still]: it is still there. Otherwise it is gone, or taken back when the
  /// note is the rider's own.
  Future<void> answer(String id, {required bool still});

  /// Notes within [withinM] of [line]; one point means around it.
  Future<List<RoadNote>> near(List<GeoPoint> line, {required int withinM});
}
