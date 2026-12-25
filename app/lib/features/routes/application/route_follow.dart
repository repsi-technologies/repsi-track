import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/models/geo_point.dart';
import '../../tracking/application/tracking_providers.dart';
import '../domain/route_follower.dart';

final _log = Logger('follow');

/// The route followed on the ride in progress; null when there is none.
/// Lives as long as the ride, on every screen (ADR-030).
final routeFollowProvider = NotifierProvider<RouteFollow, FollowState?>(
  RouteFollow.new,
);

class RouteFollow extends Notifier<FollowState?> {
  static const _key = 'followed_route';

  /// Enough of a recovered ride's track to find the place again.
  static const _replayed = 400;

  RouteFollower? _follower;

  @override
  FollowState? build() {
    _follower = null;
    ref.listen(rideRecorderProvider.select((r) => r.rideId), (before, ride) {
      if (ride == null) {
        if (before != null) stop();
      } else if (_follower == null) {
        _restore(ride);
      }
    }, fireImmediately: true);
    ref.listen(rideRecorderProvider.select((r) => (r.lastFix, r.lastFixAt)), (
      _,
      fix,
    ) {
      final f = _follower;
      final (at, fixedAt) = fix;
      if (f == null || at == null || fixedAt == null) return;
      state = f.update(
        at,
        fixedAt,
        accuracyM: ref.read(rideRecorderProvider).lastAccuracyM ?? 0,
      );
    });
    return null;
  }

  /// Follows [route] for the ride in progress.
  Future<void> follow(FollowedRoute route) async {
    final ride = ref.read(rideRecorderProvider).rideId;
    if (ride == null || route.points.length < 2) return;
    _begin(route);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({'ride': ride, 'route': route.toJson()}),
      );
    } catch (e) {
      _log.info('route not kept: $e');
    }
  }

  Future<void> stop() async {
    _follower = null;
    state = null;
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (e) {
      _log.info('route not cleared: $e');
    }
  }

  void _begin(FollowedRoute route) {
    final f = _follower = RouteFollower(route);
    final track = ref.read(rideRecorderProvider).track;
    final step = (track.length / _replayed).ceil();
    for (var i = 0; i < track.length; i += step) {
      final p = track[i];
      f.update(GeoPoint(p.lat, p.lng), p.timeUtc, accuracyM: p.accuracyM);
    }
    state = f.state;
  }

  /// The app was closed in the middle of the ride.
  Future<void> _restore(String ride) async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (saved == null || !ref.mounted || _follower != null) return;
      final m = jsonDecode(saved) as Map<String, dynamic>;
      if (m['ride'] != ride || ref.read(rideRecorderProvider).rideId != ride) {
        return;
      }
      _begin(FollowedRoute.fromJson(m['route'] as Map<String, dynamic>));
    } catch (e) {
      _log.info('route not restored: $e');
    }
  }
}
