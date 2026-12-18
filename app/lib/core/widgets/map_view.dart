import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../config/env.dart';
import '../models/geo_point.dart';
import '../theme/app_theme.dart';
import 'avatar.dart';
import 'buttons.dart';

/// Tiles can be switched off (tests, data saver). The map then shows a dark
/// grid so layouts stay identical.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);

/// Where map pictures come from (ADR-009).
class MapTileSource {
  const MapTileSource({
    required this.urlTemplate,
    required this.attribution,
    required this.darken,
  });

  /// CARTO's dark map when the build has a key; otherwise OpenStreetMap's own
  /// server, which needs none. Its light style is recoloured in the app.
  factory MapTileSource.forKey(String key) => key.isEmpty
      ? const MapTileSource(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          attribution: '© OpenStreetMap contributors',
          darken: true,
        )
      : MapTileSource(
          urlTemplate:
              'https://basemaps.cartocdn.com/rastertiles/dark_all/{z}/{x}/{y}.png?key=${Uri.encodeQueryComponent(key)}',
          attribution: '© OpenStreetMap contributors, © CARTO',
          darken: false,
        );

  final String urlTemplate;
  final String attribution;
  final bool darken;

  /// OSM asks every app to identify itself; library defaults may be blocked.
  static const userAgent =
      'RepsiTrack/${Env.appVersion} (+https://track.repsi.app)';

  /// Browsers already send the site's address. A custom User-Agent there needs
  /// a permission OSM's server doesn't give, which would block every tile.
  static Map<String, String> headers({required bool web}) =>
      web ? {} : {'User-Agent': userAgent};

  /// Light map → black and white night map: brightness inverted, contrast
  /// raised so streets and names stay readable in sunlight.
  static const night = ColorFilter.matrix(<double>[
    -0.308, -1.037, -0.105, 0, 364, //
    -0.308, -1.037, -0.105, 0, 364, //
    -0.308, -1.037, -0.105, 0, 364, //
    0, 0, 0, 1, 0,
  ]);
}

/// A rider marker on the map.
class MapRider {
  const MapRider({
    required this.id,
    required this.name,
    required this.position,
    this.headingDeg,
    this.online = true,
    this.isLeader = false,
  });
  final String id;
  final String name;
  final GeoPoint position;
  final double? headingDeg;
  final bool online;
  final bool isLeader;
}

/// REPSI dark map. Wraps flutter_map so screens never depend on the map
/// library directly (Google Maps can replace it later, ADR-009).
class RepsiMap extends ConsumerStatefulWidget {
  const RepsiMap({
    super.key,
    required this.center,
    this.zoom = 15,
    this.route = const [],
    this.me,
    this.riders = const [],
    this.start,
    this.finish,
    this.interactive = true,
    this.fitRoute = false,
    this.follow = false,
    this.onRiderTap,
  });

  @visibleForTesting
  static const meKey = ValueKey('map-me');

  final GeoPoint center;
  final double zoom;
  final List<GeoPoint> route;
  final GeoPoint? me;
  final List<MapRider> riders;
  final GeoPoint? start;
  final GeoPoint? finish;
  final bool interactive;
  final bool fitRoute;

  /// Keeps [me] in the middle until the rider drags the map away.
  final bool follow;
  final void Function(MapRider rider)? onRiderTap;

  @override
  ConsumerState<RepsiMap> createState() => _RepsiMapState();
}

class _RepsiMapState extends ConsumerState<RepsiMap> {
  final _map = MapController();
  final _source = MapTileSource.forKey(Env.mapTilesKey);
  late final _tiles = NetworkTileProvider(
    headers: MapTileSource.headers(web: kIsWeb),
  );
  bool _ready = false;
  bool _following = true;

  static LatLng _ll(GeoPoint p) => LatLng(p.lat, p.lng);

  @override
  void didUpdateWidget(RepsiMap old) {
    super.didUpdateWidget(old);
    if (widget.me != old.me) {
      // After this frame: moving the camera rebuilds the map's layers.
      WidgetsBinding.instance.addPostFrameCallback((_) => _centreOnMe());
    }
  }

  void _centreOnMe() {
    final me = widget.me;
    if (!mounted || !_ready || !widget.follow || !_following || me == null) {
      return;
    }
    _map.move(_ll(me), _map.camera.zoom);
  }

  void _onMapEvent(MapEvent e) {
    // Only a drag means "let me look around"; zooming keeps following.
    if (widget.follow &&
        _following &&
        e is MapEventMoveStart &&
        e.source == MapEventSource.dragStart) {
      setState(() => _following = false);
    }
  }

  Widget _tileLayer() => TileLayer(
    urlTemplate: _source.urlTemplate,
    tileProvider: _tiles,
    maxNativeZoom: 19,
  );

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tiles = ref.watch(mapTilesEnabledProvider);
    final RepsiMap(
      :center,
      :zoom,
      :route,
      :me,
      :riders,
      :start,
      :finish,
      :interactive,
      :fitRoute,
      :onRiderTap,
    ) = widget;
    final routeLl = route.map(_ll).toList();
    final map = Semantics(
      label: 'Map',
      child: FlutterMap(
        mapController: _map,
        options: MapOptions(
          onMapReady: () => _ready = true,
          onMapEvent: _onMapEvent,
          initialCenter: _ll(center),
          initialZoom: zoom,
          backgroundColor: AppColors.ink,
          initialCameraFit: fitRoute && routeLl.length > 1
              ? CameraFit.coordinates(
                  coordinates: routeLl,
                  padding: const EdgeInsets.all(48),
                )
              : null,
          interactionOptions: InteractionOptions(
            flags: interactive
                ? InteractiveFlag.all & ~InteractiveFlag.rotate
                : InteractiveFlag.none,
          ),
        ),
        children: [
          if (tiles)
            _source.darken
                ? ColorFiltered(
                    colorFilter: MapTileSource.night,
                    child: _tileLayer(),
                  )
                : _tileLayer()
          else
            const _GridBackdrop(),
          if (routeLl.length > 1)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: routeLl,
                  strokeWidth: 5.5,
                  color: AppColors.flame,
                  // Separates the route from busy streets.
                  borderStrokeWidth: 2,
                  borderColor: AppColors.ink,
                ),
              ],
            ),
          MarkerLayer(
            markers: [
              if (start != null)
                Marker(
                  point: _ll(start),
                  width: 22,
                  height: 22,
                  child: const _EndpointDot(color: AppColors.text),
                ),
              if (finish != null)
                Marker(
                  point: _ll(finish),
                  width: 26,
                  height: 26,
                  child: const _FinishFlag(),
                ),
              for (final r in riders)
                Marker(
                  point: _ll(r.position),
                  width: 48,
                  height: 48,
                  child: GestureDetector(
                    onTap: onRiderTap == null ? null : () => onRiderTap(r),
                    child: RiderAvatar(
                      name: r.name,
                      size: 40,
                      ringColor: r.online
                          ? (r.isLeader ? AppColors.flame : AppColors.text)
                          : AppColors.textMuted,
                    ),
                  ),
                ),
              if (me != null)
                Marker(
                  key: RepsiMap.meKey,
                  point: _ll(me),
                  width: 44,
                  height: 44,
                  child: const _MeMarker(),
                ),
            ],
          ),
          if (tiles)
            SimpleAttributionLayer(
              backgroundColor: const Color(0xB3000000),
              foregroundColor: AppColors.textSecondary,
              builder: (_) => Text(
                _source.attribution,
                style: const TextStyle(fontSize: 10),
              ),
            ),
        ],
      ),
    );
    if (!widget.follow || _following || me == null) return map;
    return Stack(
      fit: StackFit.expand,
      children: [
        map,
        Positioned(
          right: AppSpacing.lg,
          bottom: AppSpacing.xxxl,
          child: MapButton(
            tooltip: 'Centre on me',
            icon: Icons.my_location_rounded,
            onTap: () {
              setState(() => _following = true);
              _centreOnMe();
            },
          ),
        ),
      ],
    );
  }
}

class _MeMarker extends StatelessWidget {
  const _MeMarker();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.flame,
        border: Border.all(color: Colors.white, width: 3),
      ),
    ),
  );
}

class _EndpointDot extends StatelessWidget {
  const _EndpointDot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.ink,
      border: Border.all(color: color, width: 4),
    ),
  );
}

class _FinishFlag extends StatelessWidget {
  const _FinishFlag();

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.text,
    ),
    child: const Icon(Icons.flag_rounded, size: 16, color: AppColors.ink),
  );
}

class _GridBackdrop extends StatelessWidget {
  const _GridBackdrop();

  @override
  Widget build(BuildContext context) =>
      const SizedBox.expand(child: CustomPaint(painter: _GridPainter()));
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.ink);
    final p = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
