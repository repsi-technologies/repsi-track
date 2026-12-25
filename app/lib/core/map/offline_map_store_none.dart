import '../models/geo_point.dart';
import 'offline_map_store.dart';

OfflineMapStore createOfflineMapStore() => const _NoOfflineMaps();

/// Browsers: a page can't hand saved map files to the map.
class _NoOfflineMaps implements OfflineMapStore {
  const _NoOfflineMaps();
  @override
  bool get supported => false;
  @override
  Future<OfflineMap?> find(String id) async => null;
  @override
  Stream<double> save(String id, List<GeoPoint> route) =>
      Stream.error(UnsupportedError('No offline maps here'));
  @override
  Future<void> delete(String id) async {}
  @override
  Future<String?> styleFor(GeoPoint at) async => null;
}
