import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../domain/ride_weather.dart';
import '../domain/route_follower.dart';
import 'routes_providers.dart';

/// Where the forecast is for: the rider's place, and the journey to follow.
typedef WeatherPlan = ({GeoPoint here, String? journeyId});

/// Wind and weather for the next hours, asked for when the rider taps.
final rideWeatherProvider = FutureProvider.autoDispose
    .family<List<StopWeather>, WeatherPlan>((ref, plan) async {
      final api = ref.watch(routePlannerProvider);
      if (api == null) return const [];
      final now = ref.read(clockProvider)();
      final j = plan.journeyId == null
          ? null
          : ref.read(journeyByIdProvider(plan.journeyId!));
      final stops = j == null
          ? weatherStops(here: plan.here, now: now)
          : weatherStops(
              here: plan.here,
              now: now,
              route: j.route,
              startM: startAlong(FollowedRoute.fromJourney(j), plan.here, now),
            );
      final places = await api.weather([for (final s in stops) s.point]);
      return matchWeather(stops, places);
    });

/// Where on the route the rider joins it: here, or its start when they are
/// somewhere else.
double startAlong(FollowedRoute route, GeoPoint here, DateTime now) {
  final f = RouteFollower(route);
  final s = f.update(here, now);
  if (s.status != FollowStatus.onRoute || route.distanceM == 0) return 0;
  return f.lineM * (1 - s.remainingM / route.distanceM);
}
