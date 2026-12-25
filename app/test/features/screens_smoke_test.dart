import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/routes/presentation/journey_plan_screen.dart';
import 'package:repsi_track/features/routes/presentation/journeys_screen.dart';
import 'package:repsi_track/features/routes/presentation/popular_routes_screen.dart';
import 'package:repsi_track/features/bikes/presentation/bike_edit_screen.dart';
import 'package:repsi_track/features/bikes/presentation/bike_service_screen.dart';
import 'package:repsi_track/features/bikes/presentation/garage_screen.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/core/widgets/map_view.dart';
import 'package:repsi_track/features/auth/presentation/login_screen.dart';
import 'package:repsi_track/features/auth/presentation/signup_screen.dart';
import 'package:repsi_track/features/auth/presentation/verify_code_screen.dart';
import 'package:repsi_track/features/discovery/presentation/group_discovery_screen.dart';
import 'package:repsi_track/features/discovery/presentation/nearby_cyclists_screen.dart';
import 'package:repsi_track/features/groups/presentation/groups_screen.dart';
import 'package:repsi_track/features/groups/presentation/join_group_screen.dart';
import 'package:repsi_track/features/groups/presentation/live_group_screen.dart';
import 'package:repsi_track/features/groups/presentation/member_details_screen.dart';
import 'package:repsi_track/features/home/presentation/home_screen.dart';
import 'package:repsi_track/features/notifications/presentation/notifications_screen.dart';
import 'package:repsi_track/features/onboarding/presentation/onboarding_screen.dart';
import 'package:repsi_track/features/onboarding/presentation/setup_needed_screen.dart';
import 'package:repsi_track/features/profile/presentation/profile_screen.dart';
import 'package:repsi_track/features/rides/presentation/live_ride_screen.dart';
import 'package:repsi_track/features/rides/presentation/ride_analytics_screen.dart';
import 'package:repsi_track/features/rides/presentation/ride_history_screen.dart';
import 'package:repsi_track/features/rides/presentation/ride_summary_screen.dart';
import 'package:repsi_track/features/garmin/presentation/garmin_screen.dart';
import 'package:repsi_track/features/samsung/presentation/samsung_screen.dart';
import 'package:repsi_track/features/safety/presentation/safety_centre_screen.dart';
import 'package:repsi_track/features/settings/presentation/about_screen.dart';
import 'package:repsi_track/features/settings/presentation/privacy_settings_screen.dart';
import 'package:repsi_track/features/settings/presentation/settings_screen.dart';
import 'package:repsi_track/features/sharing/presentation/live_sharing_screen.dart';

/// Renders every screen that doesn't need device plugins at small phone,
/// large phone and tablet sizes. Any RenderFlex overflow or build exception
/// fails the test. Backend is unconfigured in tests, so Supabase-backed
/// providers return empty; dev-flavor preview data fills the rest.
Future<void> _loadRealFonts() async {
  // Test default font draws every glyph as a full em square, which
  // exaggerates widths ~1.6x. Load the shipped fonts so overflow checks
  // reflect real devices.
  final loader = FontLoader('IBMPlexSans');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/IBMPlexSans-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  final display = FontLoader('SofiaSansExtraCondensed')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/SofiaSansExtraCondensed.ttf').readAsBytesSync(),
        ),
      ),
    );
  await display.load();
}

void main() {
  setUpAll(_loadRealFonts);

  // Size, and how far the rider has turned up the system text size.
  const sizes = {
    'small phone 360x640': (Size(360, 640), 1.0),
    'small phone with large text': (Size(360, 640), 1.3),
    'large phone 412x915': (Size(412, 915), 1.0),
    'phone on its side 780x360': (Size(780, 360), 1.0),
    'tablet 768x1024': (Size(768, 1024), 1.0),
  };

  final screens = <String, Widget Function()>{
    'setup needed': () => const SetupNeededScreen(),
    'login': () => const LoginScreen(),
    'sign up': () => const SignUpScreen(),
    'verify code': () =>
        const VerifyCodeScreen(email: 'rider@example.com', isSignUp: false),
    'onboarding': () => const OnboardingScreen(),
    'home': () => const HomeScreen(),
    'live ride': () => const LiveRideScreen(),
    'ride summary': () => const RideSummaryScreen(rideId: 'r1'),
    'ride summary (missing)': () => const RideSummaryScreen(rideId: 'nope'),
    'ride history': () => const RideHistoryScreen(),
    'ride analytics': () => const RideAnalyticsScreen(),
    'nearby cyclists': () => const NearbyCyclistsScreen(),
    'group discovery': () => const GroupDiscoveryScreen(),
    'groups hub': () => const GroupsScreen(),
    'live group': () => const LiveGroupScreen(groupId: 'preview'),
    'member details': () =>
        const MemberDetailsScreen(groupId: 'preview', memberId: 'p3'),
    'join group': () => const JoinGroupScreen(code: '7K2M9QXP'),
    'live sharing': () => const LiveSharingScreen(),
    'safety centre': () => const SafetyCentreScreen(),
    'notifications': () => const NotificationsScreen(),
    'profile': () => const ProfileScreen(),
    'settings': () => const SettingsScreen(),
    'privacy settings': () => const PrivacySettingsScreen(),
    'about': () => const AboutScreen(),
    'garage': () => const GarageScreen(),
    'add bike': () => const BikeEditScreen(),
    'edit bike': () => const BikeEditScreen(bikeId: 'b1'),
    'bike service': () => const BikeServiceScreen(bikeId: 'b1'),
    'journeys': () => const JourneysScreen(),
    'journey': () => const JourneyScreen(journeyId: 'j1'),
    'plan a journey': () => const JourneyPlanScreen(),
    'popular routes': () => const PopularRoutesScreen(),
    'garmin': () => const GarminScreen(),
    'samsung': () => const SamsungScreen(),
  };

  for (final size in sizes.entries) {
    for (final screen in screens.entries) {
      testWidgets('${screen.key} renders at ${size.key}', (tester) async {
        tester.view.physicalSize = size.value.$1;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = size.value.$2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              mapTilesEnabledProvider.overrideWithValue(false),
              previewDataProvider.overrideWithValue(true),
              supabaseClientProvider.overrideWithValue(null),
            ],
            child: MaterialApp(theme: AppTheme.dark(), home: screen.value()),
          ),
        );
        // Fixed pumps: some screens have endless animations (live dot, radar).
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(tester.takeException(), isNull);

        // Unmount so Drift stream timers and periodic tickers are disposed.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }

  testWidgets('home shows Start Ride and opens nothing without a router', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          mapTilesEnabledProvider.overrideWithValue(false),
          previewDataProvider.overrideWithValue(false),
          supabaseClientProvider.overrideWithValue(null),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const HomeScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('START RIDE'), findsOneWidget);
    // Prod-like (no preview data): empty state instead of fake rides.
    expect(
      find.text('Your rides will appear here after your first ride.'),
      findsOneWidget,
    );
    expect(find.text('This week'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
