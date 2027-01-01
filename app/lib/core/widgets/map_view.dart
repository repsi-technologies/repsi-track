import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_mapigrade/flutter_mapigrade.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:logging/logging.dart';

import '../config/env.dart';
import '../models/geo_point.dart';
import '../models/route_line.dart';
import '../theme/app_theme.dart';
import 'avatar.dart';
import 'buttons.dart';

final _log = Logger('map');

/// Tiles can be switched off (tests, data saver). The map then shows a dark
/// grid so layouts stay identical.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);

/// REPSI's own dark map, drawn on the device from OpenFreeMap's OpenStreetMap
/// data (ADR-009). Sharp at every zoom, and only main roads and cities when
/// zoomed out. The public live page uses the same style file.
abstract final class RepsiMapStyle {
  static const asset = 'asset://assets/map/repsi_dark.json';
  static const attribution =
      '© OpenFreeMap © OpenMapTiles © OpenStreetMap contributors';
}

/// Map pictures for devices that can't draw [RepsiMapStyle]: Android 9 and
/// older, Windows, Linux and phone browsers (ADR-009).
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

/// Something on the road that a rider noted.
class MapNote {
  const MapNote({
    required this.id,
    required this.icon,
    required this.label,
    required this.position,
  });
  final String id;
  final IconData icon;
  final String label;
  final GeoPoint position;
}

/// One cell of a popular-routes layer: its middle and how ridden it is,
/// 0 (a little) to 1 (the most in view).
class MapHeatCell {
  const MapHeatCell(this.center, this.weight);
  final GeoPoint center;
  final double weight;
}

/// REPSI dark map. Wraps flutter_map so screens never depend on the map
/// library directly (Google Maps can replace it later, ADR-009).
class RepsiMap extends ConsumerStatefulWidget {
  const RepsiMap({
    super.key,
    required this.center,
    this.zoom = 15,
    this.route = RouteLine.empty,
    this.me,
    this.riders = const [],
    this.notes = const [],
    this.start,
    this.finish,
    this.interactive = true,
    this.fitRoute = false,
    this.follow = false,
    this.fitRiders = false,
    this.riderPadding = const EdgeInsets.all(64),
    this.onRiderTap,
    this.otherLines = const [],
    this.styleJson,
    this.heat = const [],
    this.heatRadiusM = 120,
  });

  @visibleForTesting
  static const meKey = ValueKey('map-me');

  final GeoPoint center;
  final double zoom;
  final RouteLine route;
  final GeoPoint? me;
  final List<MapRider> riders;

  /// Drawn under the riders.
  final List<MapNote> notes;
  final GeoPoint? start;
  final GeoPoint? finish;
  final bool interactive;
  final bool fitRoute;

  /// Keeps [me] in the middle until the rider drags the map away.
  final bool follow;

  /// Keeps [me] and [riders] in view until the rider moves the map. Riders
  /// without signal only count when nobody else is there: they may be far off.
  final bool fitRiders;

  /// Room around them, for what covers the map.
  final EdgeInsets riderPadding;
  final void Function(MapRider rider)? onRiderTap;

  /// Lines drawn in grey under [route]: other ways the rider could go.
  final List<List<GeoPoint>> otherLines;

  /// A style to draw instead of the usual one: a map saved on the phone.
  final String? styleJson;

  /// Where riders go most (ADR-027). White, never orange: nothing is live.
  final List<MapHeatCell> heat;
  final double heatRadiusM;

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

  /// Draws the map from data; false switches to ready-made pictures.
  bool _vector = MapigradeLayer.isSupported;
  final _metrics = MapigradeMetrics();
  Timer? _firstPicture;

  static final _style = StyleSource.url(RepsiMapStyle.asset);
  static final _jumpColor = AppColors.flame.withValues(alpha: 0.6);

  static LatLng _ll(GeoPoint p) => LatLng(p.lat, p.lng);

  /// The ride screen repaints every second; a route of thousands of points
  /// is converted once.
  static final _converted = Expando<List<LatLng>>();
  static List<LatLng> _line(List<GeoPoint> l) =>
      _converted[l] ??= [for (final p in l) _ll(p)];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Counts only while the map can be seen: a covered map draws nothing.
    if (!_vector || _drawn || !TickerMode.valuesOf(context).enabled) {
      _firstPicture?.cancel();
      _firstPicture = null;
    } else {
      _firstPicture ??= Timer(_patience, _checkPicture);
    }
  }

  /// The engine also draws the route, so a device whose graphics driver
  /// defeats it would show neither map nor route, without any error.
  static const _patience = Duration(seconds: 10);

  bool get _drawn => _metrics.snapshot().displayedFrames > 0;

  void _checkPicture() {
    _firstPicture = null;
    if (!mounted || !_vector || _drawn) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      _firstPicture = Timer(_patience, _checkPicture);
      return;
    }
    _usePictures('nothing drawn in ${_patience.inSeconds} s');
  }

  void _usePictures(String why) {
    if (!_vector || !mounted) return;
    _log.warning('switching to map pictures: $why');
    setState(() => _vector = false);
  }

  @override
  void didUpdateWidget(RepsiMap old) {
    super.didUpdateWidget(old);
    if (widget.me != old.me ||
        (widget.fitRiders && !listEquals(_toFit(widget), _toFit(old)))) {
      // After this frame: moving the camera rebuilds the map's layers.
      WidgetsBinding.instance.addPostFrameCallback((_) => _recentre());
    }
  }

  static List<LatLng> _toFit(RepsiMap map) {
    final online = [
      if (map.me != null) _ll(map.me!),
      for (final r in map.riders)
        if (r.online) _ll(r.position),
    ];
    return online.isNotEmpty
        ? online
        : [for (final r in map.riders) _ll(r.position)];
  }

  CameraFit? _ridersFit() {
    final all = _toFit(widget);
    return all.isEmpty
        ? null
        : CameraFit.coordinates(
            coordinates: all,
            padding: widget.riderPadding,
            maxZoom: 16,
          );
  }

  void _recentre() {
    if (!mounted || !_ready || !_following) return;
    if (widget.fitRiders) {
      final fit = _ridersFit();
      if (fit != null) _map.fitCamera(fit);
    } else if (widget.follow && widget.me != null) {
      _map.move(_ll(widget.me!), _map.camera.zoom);
    }
  }

  void _onMapEvent(MapEvent e) {
    if (!_following) return;
    // Only a drag means "let me look around"; zooming keeps following. A fit
    // sets the zoom itself, so there zooming counts too.
    final moved =
        e is MapEventMoveStart && e.source == MapEventSource.dragStart;
    final zoomed =
        (e is MapEventMoveStart &&
            e.source == MapEventSource.multiFingerGestureStart) ||
        e is MapEventDoubleTapZoomStart ||
        e is MapEventScrollWheelZoom;
    if ((widget.follow && moved) || (widget.fitRiders && (moved || zoomed))) {
      setState(() => _following = false);
    }
  }

  Widget _tileLayer() => TileLayer(
    urlTemplate: _source.urlTemplate,
    tileProvider: _tiles,
    maxNativeZoom: 19,
  );

  void _onVectorError(MapigradeException e) {
    _log.warning('map: ${e.message}');
    if (e is MapigradeCreateException ||
        (e is MapigradeRenderException && !_drawn)) {
      _usePictures(e.message);
    }
  }

  @override
  void dispose() {
    _firstPicture?.cancel();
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
    final parts = [
      for (final part in route.parts)
        if (part.length > 1) part.map(_ll).toList(),
    ];
    final jumps = [
      for (final (a, b) in route.jumps) [_ll(a), _ll(b)],
    ];
    final vector = tiles && _vector;
    final markers = MarkerLayer(
      markers: _markers(me, riders, widget.notes, start, finish, onRiderTap),
    );
    final extras = <Widget>[
      if (widget.heat.isNotEmpty)
        CircleLayer(
          circles: [
            for (final c in widget.heat)
              CircleMarker(
                point: _ll(c.center),
                radius: widget.heatRadiusM,
                useRadiusInMeter: true,
                color: AppColors.text.withValues(
                  alpha: 0.08 + 0.5 * c.weight.clamp(0, 1),
                ),
              ),
          ],
        ),
      if (widget.otherLines.isNotEmpty)
        PolylineLayer(
          polylines: [
            for (final l in widget.otherLines)
              if (l.length > 1)
                Polyline(
                  points: _line(l),
                  strokeWidth: 4,
                  color: AppColors.textMuted,
                  borderStrokeWidth: 1.5,
                  borderColor: AppColors.ink,
                ),
          ],
        ),
    ];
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
          backgroundGridOptions: null,
          minZoom: 3,
          maxZoom: 19,
          initialCameraFit: widget.fitRiders
              ? _ridersFit()
              : fitRoute && parts.isNotEmpty
              ? CameraFit.coordinates(
                  coordinates: [for (final p in parts) ...p],
                  padding: const EdgeInsets.all(48),
                  // A ride around the block still shows its streets.
                  maxZoom: 17,
                )
              : null,
          interactionOptions: InteractionOptions(
            flags: interactive
                ? InteractiveFlag.all & ~InteractiveFlag.rotate
                : InteractiveFlag.none,
          ),
        ),
        children: [
          if (vector)
            MapigradeLayer(
              style: widget.styleJson == null
                  ? _style
                  : StyleSource.json(widget.styleJson!),
              defaultUserAgent: MapTileSource.userAgent,
              onError: _onVectorError,
              metrics: _metrics,
              children: [
                ...extras,
                // Under the street names, so they stay readable.
                MapigradePolylineLayer(
                  polylines: [
                    for (final j in jumps)
                      MapigradePolyline(
                        points: j,
                        strokeWidth: 3,
                        color: _jumpColor,
                        dashes: const [0, 2.4],
                      ),
                    for (final p in parts)
                      MapigradePolyline(
                        points: p,
                        strokeWidth: 5.5,
                        color: AppColors.flame,
                        borderStrokeWidth: 2,
                        borderColor: AppColors.ink,
                      ),
                  ],
                ),
                markers,
              ],
            )
          else ...[
            if (!tiles)
              const _GridBackdrop()
            else if (_source.darken)
              ColorFiltered(
                colorFilter: MapTileSource.night,
                child: _tileLayer(),
              )
            else
              _tileLayer(),
            ...extras,
            PolylineLayer(
              polylines: [
                for (final j in jumps)
                  Polyline(
                    points: j,
                    strokeWidth: 3,
                    color: _jumpColor,
                    pattern: const StrokePattern.dotted(spacingFactor: 2.4),
                  ),
                for (final p in parts)
                  Polyline(
                    points: p,
                    strokeWidth: 5.5,
                    color: AppColors.flame,
                    // Separates the route from busy streets.
                    borderStrokeWidth: 2,
                    borderColor: AppColors.ink,
                  ),
              ],
            ),
            markers,
          ],
          if (tiles)
            SimpleAttributionLayer(
              backgroundColor: const Color(0xB3000000),
              foregroundColor: AppColors.textSecondary,
              builder: (_) => Text(
                vector ? RepsiMapStyle.attribution : _source.attribution,
                style: const TextStyle(fontSize: 10),
              ),
            ),
        ],
      ),
    );
    final fits = widget.fitRiders;
    if (_following || !(fits || (widget.follow && me != null))) return map;
    return Stack(
      fit: StackFit.expand,
      children: [
        map,
        Positioned(
          right: AppSpacing.lg,
          bottom: fits
              ? widget.riderPadding.bottom - AppSpacing.xl
              : AppSpacing.xxxl,
          child: MapButton(
            tooltip: fits ? 'Show everyone' : 'Centre on me',
            icon: fits ? Icons.zoom_out_map_rounded : Icons.my_location_rounded,
            onTap: () {
              setState(() => _following = true);
              _recentre();
            },
          ),
        ),
      ],
    );
  }
}

List<Marker> _markers(
  GeoPoint? me,
  List<MapRider> riders,
  List<MapNote> notes,
  GeoPoint? start,
  GeoPoint? finish,
  void Function(MapRider rider)? onRiderTap,
) => [
  if (start != null)
    Marker(
      point: _RepsiMapState._ll(start),
      width: 22,
      height: 22,
      child: const _EndpointDot(color: AppColors.text),
    ),
  if (finish != null)
    Marker(
      point: _RepsiMapState._ll(finish),
      width: 26,
      height: 26,
      child: const _FinishFlag(),
    ),
  for (final n in notes)
    Marker(
      key: ValueKey('note-${n.id}'),
      point: _RepsiMapState._ll(n.position),
      width: 30,
      height: 30,
      child: Semantics(
        label: n.label,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.ink,
            border: Border.all(color: AppColors.text, width: 2),
          ),
          child: Icon(n.icon, size: 16, color: AppColors.text),
        ),
      ),
    ),
  for (final r in riders)
    Marker(
      point: _RepsiMapState._ll(r.position),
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
      point: _RepsiMapState._ll(me),
      width: 44,
      height: 44,
      child: const _MeMarker(),
    ),
];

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
