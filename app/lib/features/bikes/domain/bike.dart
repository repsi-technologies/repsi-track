import 'dart:typed_data';

import 'bike_service.dart';

/// Kinds of bike a rider can add (ADR-026). The order is the order of the
/// picker: road bikes first.
enum BikeKind {
  road('Road bike'),
  gravel('Gravel bike'),
  mtb('Mountain bike'),
  hybrid('Hybrid'),
  tt('TT / triathlon'),
  ebike('E-bike'),
  fixie('Fixie / single speed'),
  folding('Folding bike'),
  kids('Kids\' bike'),
  other('Other');

  const BikeKind(this.label);
  final String label;

  static BikeKind parse(String? name) => BikeKind.values.firstWhere(
    (t) => t.name == name,
    orElse: () => BikeKind.other,
  );
}

/// One of the rider's bikes.
class Bike {
  const Bike({
    required this.id,
    required this.type,
    this.brand = '',
    this.model = '',
    this.nickname = '',
    this.photo,
    this.isDefault = false,
    this.service = const ServicePlan(),
  });

  final String id;
  final BikeKind type;
  final String brand;
  final String model;
  final String nickname;

  /// The rider's own photo (JPEG); null shows the built-in drawing.
  final Uint8List? photo;
  final bool isDefault;

  /// Changed through `BikeController.saveService`, not with the other fields.
  final ServicePlan service;

  static const maxText = 40;

  /// "Bianchi Oltre", or the nickname, or the type.
  String get name {
    if (nickname.isNotEmpty) return nickname;
    final bm = '$brand $model'.trim();
    return bm.isEmpty ? type.label : bm;
  }

  /// What goes under [name]: the make and model when the nickname is shown,
  /// and the type.
  String get detail {
    final bm = '$brand $model'.trim();
    if (nickname.isNotEmpty && bm.isNotEmpty) return '$bm · ${type.label}';
    return type.label;
  }
}

/// Distance per bike id over [rides] (`(bikeId, metres)`); rides without
/// a bike are left out.
Map<String, double> metresPerBike(Iterable<(String?, double)> rides) {
  final m = <String, double>{};
  for (final (bike, metres) in rides) {
    if (bike == null) continue;
    m[bike] = (m[bike] ?? 0) + metres;
  }
  return m;
}

/// Trims and caps what the rider typed in a bike field.
String cleanBikeText(String raw) {
  final s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  return s.length > Bike.maxText ? s.substring(0, Bike.maxText).trim() : s;
}
