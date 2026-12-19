import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/models/route_line.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/core/widgets/map_view.dart';
import 'package:repsi_track/core/widgets/route_sketch.dart';
import 'package:repsi_track/features/home/presentation/home_screen.dart';
import 'package:repsi_track/features/rides/application/rides_providers.dart';
import 'package:repsi_track/features/rides/domain/ride_models.dart';
import 'package:repsi_track/features/rides/presentation/ride_history_screen.dart';
import 'package:repsi_track/features/rides/presentation/ride_summary_screen.dart';

class _Uploads extends Notifier<int> {
  @override
  int build() => 0;
  void finished() => state++;
}

final _uploads = NotifierProvider<_Uploads, int>(_Uploads.new);

final _ride = RideRecord(
  id: 'r1',
  title: 'Morning ride',
  startedAt: DateTime.utc(2026, 12, 18, 1),
  distanceM: 18900,
  movingTime: const Duration(minutes: 52),
  elapsedTime: const Duration(minutes: 60),
  avgSpeedMps: 6,
  maxSpeedMps: 10,
  elevationGainM: 60,
  elevationLossM: 60,
  route: RouteLine.empty,
  elevationProfile: const [900, 930, 910],
);

final _still = RideRecord(
  id: 'still',
  title: 'Night ride',
  startedAt: DateTime.utc(2026, 12, 17, 16),
  distanceM: 12,
  movingTime: const Duration(seconds: 8),
  elapsedTime: const Duration(minutes: 3),
  avgSpeedMps: 1,
  maxSpeedMps: 1,
  elevationGainM: 0,
  elevationLossM: 0,
  route: RouteLine.empty,
);

/// Rides are re-read after every upload, about every 30 s during a ride.
/// What the rider is looking at must stay on screen while that happens.
void main() {
  Future<ProviderContainer> pumpScreen(WidgetTester t, Widget screen) async {
    t.view.physicalSize = const Size(412, 915);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        mapTilesEnabledProvider.overrideWithValue(false),
        previewDataProvider.overrideWithValue(false),
        supabaseClientProvider.overrideWithValue(null),
        rideHistoryProvider.overrideWith((ref) async {
          ref.watch(_uploads);
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return [_ride, _still];
        }),
      ],
    );
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: AppTheme.dark(), home: screen),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
    return c;
  }

  Future<void> unmount(WidgetTester t, ProviderContainer c) async {
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpWidget(const SizedBox());
    c.dispose();
    await t.pump(const Duration(seconds: 1));
  }

  for (final (name, screen) in [
    ('home', const HomeScreen()),
    ('ride history', const RideHistoryScreen()),
    ('ride summary', const RideSummaryScreen(rideId: 'r1')),
  ]) {
    testWidgets('$name keeps showing the ride while it refreshes', (t) async {
      final c = await pumpScreen(t, screen);
      expect(find.text('Morning ride'), findsOneWidget);
      c.read(_uploads.notifier).finished();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('Morning ride'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await unmount(t, c);
    });
  }

  testWidgets('ride summary stays where the rider scrolled to', (t) async {
    final c = await pumpScreen(t, const RideSummaryScreen(rideId: 'r1'));
    await t.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await t.pump();
    double offset() =>
        t.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;
    final before = offset();
    expect(before, greaterThan(100));
    c.read(_uploads.notifier).finished();
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
    expect(offset(), before);
    await unmount(t, c);
  });

  testWidgets('a ride that went nowhere says so instead of zeros', (t) async {
    final c = await pumpScreen(t, const RideSummaryScreen(rideId: 'still'));
    expect(find.text('No distance recorded'), findsOneWidget);
    expect(find.text('Average speed'), findsNothing);
    expect(find.text('Share ride'), findsNothing);
    expect(find.byTooltip('Share'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
    await unmount(t, c);
  });

  group('elevation scale', () {
    test('a flat ride looks flat: centimetres are not a mountain', () {
      final (low, high) = ElevationChart.scale(const [986.14, 986.12, 986.10]);
      expect(high - low, 20);
      expect((low + high) / 2, closeTo(986.12, 0.01));
    });

    test('a hilly ride uses its own range', () {
      expect(ElevationChart.scale(const [900, 1120, 950]), (900.0, 1120.0));
    });
  });
}
