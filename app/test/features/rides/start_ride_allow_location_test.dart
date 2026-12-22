import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/core/widgets/map_view.dart';
import 'package:repsi_track/features/rides/application/preflight.dart';
import 'package:repsi_track/features/rides/presentation/start_ride_screen.dart';
import 'package:repsi_track/features/tracking/application/location_access_providers.dart';
import 'package:repsi_track/features/tracking/data/location_access_service.dart';
import 'package:repsi_track/features/tracking/domain/location_access.dart';

class _FakeAccess extends LocationAccessService {
  _FakeAccess();
  var access = LocationAccess.denied;
  var asked = 0;

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<LocationAccess> request() async {
    asked++;
    return access = LocationAccess.granted;
  }
}

void main() {
  // On a phone the checks fill the screen; the rider must not be left with a
  // grey START RIDE and the way to allow location out of sight.
  testWidgets('the bottom button asks for location, then starts the ride', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final loc = _FakeAccess();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          mapTilesEnabledProvider.overrideWithValue(false),
          previewDataProvider.overrideWithValue(false),
          supabaseClientProvider.overrideWithValue(null),
          locationAccessServiceProvider.overrideWithValue(loc),
          preflightProvider.overrideWith(
            (ref) async => PreflightResult([
              PreflightCheck(
                'Location permission',
                '',
                loc.access == LocationAccess.granted
                    ? CheckState.ok
                    : CheckState.fail,
                blocking: true,
              ),
            ], locationAccess: loc.access),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const StartRideScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('START RIDE'), findsNothing);
    await tester.tap(find.text('ALLOW LOCATION'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(loc.asked, 1);
    expect(find.text('ALLOW LOCATION'), findsNothing);
    final start = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('START RIDE'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(start.onPressed, isNotNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
