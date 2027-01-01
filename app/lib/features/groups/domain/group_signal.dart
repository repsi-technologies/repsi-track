/// What a rider can tell their group with one tap (ADR-040).
enum SignalKind {
  puncture('puncture', 'Puncture', 'has a puncture'),
  wait('wait', 'Wait for me', 'asks you to wait'),
  rest('break', 'Taking a break', 'is taking a break'),
  go('go', 'All good, ride on', 'says all good, ride on');

  const SignalKind(this.wire, this.label, this._says);

  /// The name on the server.
  final String wire;

  /// On the button.
  final String label;
  final String _says;

  static SignalKind? fromWire(String? s) {
    for (final k in values) {
      if (k.wire == s) return k;
    }
    return null;
  }
}

/// A signal from someone else in the group.
class GroupSignal {
  const GroupSignal({
    required this.id,
    required this.name,
    required this.kind,
    required this.at,
  });

  final String id;
  final String name;
  final SignalKind kind;
  final DateTime at;

  /// Null for a kind this version of the app doesn't know.
  static GroupSignal? parse(Map<String, dynamic> m, DateTime now) {
    final kind = SignalKind.fromWire(m['signal'] as String?);
    final id = m['id'], name = m['name'], ago = m['ago_s'];
    if (kind == null || id is! String || name is! String || ago is! num) {
      return null;
    }
    return GroupSignal(
      id: id,
      name: name,
      kind: kind,
      // The age, not the time: the phone's clock may be wrong.
      at: now.subtract(Duration(seconds: ago.round().clamp(0, 86400))),
    );
  }

  String get text => '$name ${kind._says}.';

  /// Out loud: first names, and how long ago if the phone was offline.
  String aloud(DateTime now) {
    final first = name.trim().split(RegExp(r'\s+')).first;
    final minutes = now.difference(at).inMinutes;
    final when = minutes < 1
        ? ''
        : minutes == 1
        ? 'One minute ago: '
        : '$minutes minutes ago: ';
    return '$when$first ${kind._says}.';
  }
}
