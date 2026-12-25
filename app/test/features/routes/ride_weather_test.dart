import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/models/geo_point.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/routes/application/routes_providers.dart';
import 'package:repsi_track/features/routes/data/routes_repository.dart';
import 'package:repsi_track/features/routes/domain/journey.dart';
import 'package:repsi_track/features/routes/domain/ride_weather.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 12, 25, 6);
  const here = GeoPoint(12.9716, 77.5946);
  WeatherHour hour(int h, {double wind = 5, double from = 0, double? rain}) =>
      WeatherHour(
        at: now.add(Duration(hours: h)),
        tempC: 24,
        windMps: wind,
        windFromDeg: from,
        rainMm: rain,
      );

  test('wind words follow the way the route goes', () {
    expect(windWords(hour(0, from: 10), 0), 'Headwind 18 km/h');
    expect(windWords(hour(0, from: 10), 350), 'Headwind 18 km/h');
    expect(windWords(hour(0, from: 180), 0), 'Tailwind 18 km/h');
    expect(windWords(hour(0, from: 90), 0), 'Crosswind 18 km/h');
    expect(windWords(hour(0, from: 270), null), 'Wind 18 km/h from the west');
    expect(windWords(hour(0, from: 359), null), 'Wind 18 km/h from the north');
    expect(windWords(hour(0, wind: 1), 0), 'Hardly any wind');
  });

  test('stops along a route: an hour apart at touring pace, with heading', () {
    // 100 km due north.
    final line = [for (var i = 0; i <= 100; i++) GeoPoint(12 + i * 0.009, 77)];
    final s = weatherStops(here: line.first, now: now, route: line);
    expect([for (final x in s) x.km], [0, 18, 36, 54]);
    expect([for (final x in s) x.at.hour], [6, 7, 8, 9]);
    for (final x in s) {
      expect(x.headingDeg! % 360, anyOf(closeTo(0, 1), closeTo(360, 1)));
    }
    // From halfway, and near the end: still the way the route goes.
    final late = weatherStops(
      here: line.last,
      now: now,
      route: line,
      startM: 99000,
    );
    expect(late, hasLength(4));
    expect(late.last.headingDeg! % 360, anyOf(closeTo(0, 1), closeTo(360, 1)));
    // Without a route: four hours right here.
    expect(weatherStops(here: here, now: now), hasLength(4));
  });

  test('each stop gets the hour closest to it', () {
    final stops = weatherStops(here: here, now: now);
    final hours = [for (var h = 0; h < 24; h++) hour(h)];
    final m = matchWeather(stops, [for (final _ in stops) hours]);
    expect([for (final w in m) w.hour.at.hour], [6, 7, 8, 9]);
  });

  SupabaseClient client(Future<http.Response> Function(http.Request) answer) =>
      SupabaseClient(
        'https://example.test',
        'key',
        httpClient: MockClient(answer),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );

  test('only a rough place leaves the phone, each place once', () async {
    late Map<String, dynamic> sent;
    final c = client((r) async {
      sent = jsonDecode(r.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'points': [
            for (final p in sent['points'] as List<dynamic>)
              {
                ...p as Map<String, dynamic>,
                'hours': [
                  {
                    'at': '2026-12-25T06:00:00Z',
                    'temp_c': 21,
                    'wind_mps': 3.2,
                    'wind_from_deg': 45,
                    'rain_mm': null,
                    'symbol': null,
                  },
                ],
              },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
        request: r,
      );
    });
    addTearDown(c.dispose);
    final w = await RoutePlannerApi(
      c,
    ).weather(const [here, GeoPoint(12.9763, 77.6012), GeoPoint(13.2, 77.7)]);
    expect(sent['points'], [
      {'lat': 13.0, 'lng': 77.6},
      {'lat': 13.2, 'lng': 77.7},
    ]);
    expect(w, hasLength(3));
    expect(w[0].single.tempC, 21);
    expect(w[1], same(w[0]));
    expect(rainWords(w[2].single), 'Rain unknown');
  });

  test('journeys are there without signal, for their rider only', () async {
    SharedPreferences.setMockInitialValues({});
    final j = Journey(
      id: 'j',
      name: 'Bengaluru to Hosur',
      from: const GeoPlace(label: 'Bengaluru, India', point: here),
      to: const GeoPlace(label: 'Hosur, India', point: GeoPoint(12.74, 77.83)),
      route: const [here, GeoPoint(12.74, 77.83)],
      distanceM: 40000,
      startsOn: DateTime(2026, 12, 25),
      finishBy: DateTime(2026, 12, 26),
    );
    var online = true;
    final c = client(
      (r) async => online
          ? http.Response(
              jsonEncode([JourneyRepository.toRow(j)]),
              200,
              headers: {'content-type': 'application/json'},
              request: r,
            )
          : throw http.ClientException('offline'),
    );
    addTearDown(c.dispose);
    ProviderContainer open(String user) {
      final p = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          supabaseClientProvider.overrideWithValue(c),
          currentUserIdProvider.overrideWithValue(user),
          networkStatusProvider.overrideWith((ref) => const Stream.empty()),
        ],
      );
      addTearDown(p.dispose);
      return p;
    }

    expect(await open('u1').read(journeysProvider.future), hasLength(1));
    online = false;
    final kept = await open('u1').read(journeysProvider.future);
    expect(kept.single.name, 'Bengaluru to Hosur');
    expect(kept.single.route, j.route);
    expect(kept.single.startsOn, j.startsOn);
    await expectLater(
      open('u2').read(journeysProvider.future),
      throwsA(anything),
    );
  });
}
