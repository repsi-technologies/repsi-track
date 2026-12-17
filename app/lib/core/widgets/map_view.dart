import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../models/geo_point.dart';
import '../theme/app_theme.dart';
import 'avatar.dart';

/// Tiles can be switched off (tests, data saver). When off, the map shows a
/// dark grid so layouts stay identical.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);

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
class RepsiMap extends ConsumerWidget {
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
    this.onRiderTap,
  });

  final GeoPoint center;
  final double zoom;
  final List<GeoPoint> route;
  final GeoPoint? me;
  final List<MapRider> riders;
  final GeoPoint? start;
  final GeoPoint? finish;
  final bool interactive;
  final bool fitRoute;
  final void Function(MapRider rider)? onRiderTap;

  static LatLng _ll(GeoPoint p) => LatLng(p.lat, p.lng);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tiles = ref.watch(mapTilesEnabledProvider);
    final routeLl = route.map(_ll).toList();
    return Semantics(
      label: 'Map',
      child: FlutterMap(
        options: MapOptions(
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
            TileLayer(
              // CARTO dark basemap (OSM data). Attribution shown below.
              urlTemplate:
                  'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
              subdomains: const ['a', 'b', 'c', 'd'],
              userAgentPackageName: 'app.repsi.repsi_track',
              maxZoom: 19,
            )
          else
            const _GridBackdrop(),
          if (routeLl.length > 1)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: routeLl,
                  strokeWidth: 9,
                  color: AppColors.flame.withValues(alpha: 0.25),
                ),
                Polyline(
                  points: routeLl,
                  strokeWidth: 4.5,
                  color: AppColors.flame,
                ),
              ],
            ),
          MarkerLayer(
            markers: [
              if (start != null)
                Marker(
                  point: _ll(start!),
                  width: 22,
                  height: 22,
                  child: const _EndpointDot(color: AppColors.text),
                ),
              if (finish != null)
                Marker(
                  point: _ll(finish!),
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
                    onTap: onRiderTap == null ? null : () => onRiderTap!(r),
                    child: RiderAvatar(
                      name: r.name,
                      size: 40,
                      ringColor: r.online
                          ? (r.isLeader ? AppColors.ember : AppColors.flame)
                          : AppColors.textMuted,
                    ),
                  ),
                ),
              if (me != null)
                Marker(
                  point: _ll(me!),
                  width: 44,
                  height: 44,
                  child: const _MeMarker(),
                ),
            ],
          ),
          if (tiles)
            SimpleAttributionLayer(
              backgroundColor: const Color(0x99000000),
              foregroundColor: AppColors.textSecondary,
              builder: (_) => const Text(
                '© OpenStreetMap · © CARTO',
                style: TextStyle(fontSize: 10),
              ),
            ),
        ],
      ),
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
        boxShadow: [
          BoxShadow(
            color: AppColors.flame.withValues(alpha: 0.6),
            blurRadius: 16,
            spreadRadius: 4,
          ),
        ],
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
