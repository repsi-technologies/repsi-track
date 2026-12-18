import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/features/watch/application/watch_providers.dart';
import 'package:repsi_track/features/watch/data/health_watch_source.dart';
import 'package:repsi_track/features/watch/domain/watch_heart_rate.dart';
import 'package:repsi_track/features/watch/presentation/watch_heart_rate_card.dart';

final _start = DateTime.utc(2026, 12, 18, 6);
final _end = _start.add(const Duration(minutes: 40));

HeartRateSample _hr(
  int minute,
  double bpm, [
  String source = 'Garmin Connect',
]) => HeartRateSample(
  at: _start.add(Duration(minutes: minute)),
  bpm: bpm,
  source: source,
);

class _Source extends Fake implements HealthWatchSource {
  _Source(this.link, [this.readings = const []]);
  WatchLink link;
  final List<HeartRateSample> readings;
  int connects = 0;

  @override
  Future<WatchLink> status() async => link;

  @override
  Future<WatchLink> connect() async {
    connects++;
    link = WatchLink.connected;
    return link;
  }

  @override
  Future<List<HeartRateSample>> heartRate(DateTime from, DateTime to) async =>
      readings;
}

Future<void> _pumpCard(WidgetTester tester, _Source source) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [healthWatchSourceProvider.overrideWithValue(source)],
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: WatchHeartRateCard(from: _start, to: _end),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('WatchHeartRate.summarize', () {
    test('averages the readings inside the ride and names the source', () {
      final s = WatchHeartRate.summarize(
        [_hr(1, 120), _hr(10, 150), _hr(20, 171), _hr(30, 139)],
        _start,
        _end,
      )!;
      expect(s.avgBpm, 145);
      expect(s.maxBpm, 171);
      expect(s.samples, 4);
      expect(s.sources, ['Garmin Connect']);
    });

    test('ignores readings before/after the ride and sensor glitches', () {
      final s = WatchHeartRate.summarize(
        [
          _hr(-5, 190), // before the start
          _hr(45, 195), // after the end
          _hr(5, 12), // glitch
          _hr(6, 250), // glitch
          _hr(10, 130),
          _hr(11, 140),
          _hr(12, 150),
        ],
        _start,
        _end,
      )!;
      expect(s.samples, 3);
      expect(s.maxBpm, 150);
    });

    test('too few readings is no heart rate at all', () {
      expect(
        WatchHeartRate.summarize([_hr(1, 120), _hr(2, 125)], _start, _end),
        isNull,
      );
    });
  });

  group('HealthWatchSource', () {
    test('web and desktop have no health store', () async {
      final web = HealthWatchSource(web: true);
      final windows = HealthWatchSource(
        platform: TargetPlatform.windows,
        web: false,
      );
      expect(await web.status(), WatchLink.unsupported);
      expect(await windows.status(), WatchLink.unsupported);
      expect(await windows.heartRate(_start, _end), isEmpty);
    });
  });

  group('WatchHeartRateCard', () {
    testWidgets('hidden where there is no health store', (tester) async {
      await _pumpCard(tester, _Source(WatchLink.unsupported));
      expect(find.text('Watch'), findsNothing);
    });

    testWidgets('offers Health Connect when it is missing', (tester) async {
      final source = _Source(WatchLink.needsHealthConnect);
      await _pumpCard(tester, source);
      expect(find.text('Get Health Connect'), findsOneWidget);
      await tester.tap(find.text('Get Health Connect'));
      await tester.pumpAndSettle();
      expect(source.connects, 1);
    });

    testWidgets('asks to connect, then shows the ride heart rate', (
      tester,
    ) async {
      final source = _Source(WatchLink.notConnected, [
        _hr(5, 130),
        _hr(15, 160),
        _hr(25, 145),
      ]);
      await _pumpCard(tester, source);
      expect(find.text('Connect watch data'), findsOneWidget);

      await tester.tap(find.text('Connect watch data'));
      await tester.pumpAndSettle();
      expect(find.text('145'), findsOneWidget); // avg
      expect(find.text('160'), findsOneWidget); // max
      expect(find.text('From Garmin Connect'), findsOneWidget);
    });

    testWidgets('says when the watch has not synced this ride yet', (
      tester,
    ) async {
      await _pumpCard(tester, _Source(WatchLink.connected));
      expect(find.text('Check again'), findsOneWidget);
    });
  });
}
