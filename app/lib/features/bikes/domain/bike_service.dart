import 'dart:convert';

/// Work a bike needs every so many kilometres. The distances are common
/// advice for road riding; every rider can change them per bike (ADR-033).
enum ServiceKind {
  lube('Oil the chain', 250),
  brakes('Check the brake pads', 1000),
  chain('Check the chain for wear', 3000),
  tyres('Check or change the tyres', 4000),
  service('Full service', 5000);

  const ServiceKind(this.label, this.defaultKm);
  final String label;
  final int defaultKm;
}

/// One reminder of one bike.
class ServiceRule {
  const ServiceRule({required this.everyKm, this.doneAt, this.on = true});
  final int everyKm;

  /// When it was last done; null counts every kilometre REPSI knows.
  final DateTime? doneAt;
  final bool on;

  ServiceRule copyWith({int? everyKm, DateTime? doneAt, bool? on}) =>
      ServiceRule(
        everyKm: everyKm ?? this.everyKm,
        doneAt: doneAt ?? this.doneAt,
        on: on ?? this.on,
      );
}

/// All reminders of a bike. Only what the rider changed is stored.
class ServicePlan {
  const ServicePlan([this._changed = const {}]);
  final Map<ServiceKind, ServiceRule> _changed;

  static const maxKm = 50000;

  /// Forgiving: this comes from the server or an older app.
  factory ServicePlan.parse(String? json) {
    if (json == null) return const ServicePlan();
    try {
      final m = jsonDecode(json) as Map<String, dynamic>;
      return ServicePlan({
        for (final k in ServiceKind.values)
          if (m[k.name] case final Map<String, dynamic> r)
            k: ServiceRule(
              everyKm: ((r['every_km'] as num?)?.toInt() ?? k.defaultKm).clamp(
                1,
                maxKm,
              ),
              doneAt: DateTime.tryParse(r['done_at'] as String? ?? '')?.toUtc(),
              on: r['on'] as bool? ?? true,
            ),
      });
    } catch (_) {
      return const ServicePlan();
    }
  }

  ServiceRule operator [](ServiceKind k) =>
      _changed[k] ?? ServiceRule(everyKm: k.defaultKm);

  ServicePlan change(ServiceKind k, ServiceRule r) =>
      ServicePlan({..._changed, k: r});

  String toJson() => jsonEncode({
    for (final MapEntry(key: k, value: r) in _changed.entries)
      k.name: {
        'every_km': r.everyKm,
        'done_at': r.doneAt?.toUtc().toIso8601String(),
        'on': r.on,
      },
  });
}

/// Where a reminder stands.
class ServiceStatus {
  const ServiceStatus(this.kind, this.rule, this.sinceM);
  final ServiceKind kind;
  final ServiceRule rule;

  /// Metres ridden on the bike since it was last done.
  final double sinceM;

  double get leftM => rule.everyKm * 1000 - sinceM;
  bool get due => rule.on && leftM <= 0;
}

/// Every reminder of a bike, from its rides (`(startedAt, metres)`).
List<ServiceStatus> serviceStatus(
  ServicePlan plan,
  Iterable<(DateTime, double)> rides,
) => [
  for (final k in ServiceKind.values)
    ServiceStatus(
      k,
      plan[k],
      rides.fold(
        0.0,
        (m, r) => plan[k].doneAt == null || r.$1.isAfter(plan[k].doneAt!)
            ? m + r.$2
            : m,
      ),
    ),
];
