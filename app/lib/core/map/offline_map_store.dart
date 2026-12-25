import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/geo_point.dart';
import 'offline_map_store_none.dart'
    if (dart.library.io) 'offline_map_store_io.dart';

/// A map kept on the phone.
class OfflineMap {
  const OfflineMap({
    required this.id,
    required this.maxZoom,
    required this.bytes,
  });
  final String id;

  /// Streets show from about 13; a very long route gets less detail.
  final int maxZoom;
  final int bytes;
}

/// Maps along a route, for roads without internet (ADR-034). Saved only when
/// the rider asks: the map service allows nothing else.
abstract interface class OfflineMapStore {
  bool get supported;
  Future<OfflineMap?> find(String id);

  /// Downloads the map around [route], reporting 0 to 1. Starting again goes
  /// on where it stopped. Cancelling the subscription stops it.
  Stream<double> save(String id, List<GeoPoint> route);
  Future<void> delete(String id);

  /// The map style, as JSON, that draws from a saved map around [at]; null
  /// when none covers it.
  Future<String?> styleFor(GeoPoint at);
}

final offlineMapStoreProvider = Provider<OfflineMapStore>(
  (ref) => createOfflineMapStore(),
);
