import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../widgets/readable_width.dart';
import '../../features/garmin/presentation/garmin_screen.dart';
import '../../features/samsung/presentation/samsung_screen.dart';
import '../../features/routes/presentation/journey_plan_screen.dart';
import '../../features/routes/presentation/journeys_screen.dart';
import '../../features/routes/presentation/popular_routes_screen.dart';
import '../../features/bikes/presentation/bike_edit_screen.dart';
import '../../features/bikes/presentation/bike_service_screen.dart';
import '../../features/bikes/presentation/garage_screen.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/signup_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/verify_code_screen.dart';
import '../../features/discovery/presentation/group_discovery_screen.dart';
import '../../features/discovery/presentation/nearby_cyclists_screen.dart';
import '../../features/groups/presentation/groups_screen.dart';
import '../../features/groups/presentation/join_group_screen.dart';
import '../../features/groups/presentation/live_group_screen.dart';
import '../../features/groups/presentation/member_details_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/permissions_screen.dart';
import '../../features/onboarding/presentation/setup_needed_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/certificate/presentation/certificate_screen.dart';
import '../../features/evidence/presentation/evidence_screen.dart';
import '../../features/rides/presentation/live_ride_screen.dart';
import '../../features/rides/presentation/network_status_screen.dart';
import '../../features/rides/presentation/ride_analytics_screen.dart';
import '../../features/rides/presentation/ride_history_screen.dart';
import '../../features/rides/presentation/ride_summary_screen.dart';
import '../../features/rides/presentation/start_ride_screen.dart';
import '../../features/safety/presentation/blocked_riders_screen.dart';
import '../../features/safety/presentation/safety_centre_screen.dart';
import '../../features/settings/presentation/about_screen.dart';
import '../../features/settings/presentation/privacy_settings_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/sharing/presentation/live_sharing_screen.dart';
import '../../features/shell/app_shell.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const setupNeeded = '/setup-needed';
  static const login = '/login';
  static const signup = '/signup';
  static const verify = '/verify';
  static const onboarding = '/onboarding';
  static const permissions = '/permissions';

  static const home = '/home';
  static const rides = '/rides';
  static const groups = '/groups';
  static const profile = '/profile';

  static const startRide = '/ride/start';
  static const liveRide = '/ride/live';
  static const network = '/ride/network';
  static String rideLog(String id) => '/ride/log/$id';
  static String rideSummary(String id) => '/ride/summary/$id';
  static String certificate(String id) => '/ride/certificate/$id';
  static const analytics = '/analytics';
  static const nearby = '/nearby';
  static const discovery = '/discover';
  static String liveGroup(String id) => '/group/$id';
  static String member(String groupId, String memberId) =>
      '/group/$groupId/member/$memberId';
  static String join(String code) => '/join/$code';
  static const share = '/share';
  static const safety = '/safety';
  static const notifications = '/notifications';
  static const settings = '/settings';
  static const privacy = '/settings/privacy';
  static const blocked = '/settings/blocked';
  static const about = '/about';
  static const garage = '/garage';
  static const bikeNew = '/garage/new';
  static String bikeEdit(String id) => '/garage/bike/$id';
  static String bikeService(String id) => '/garage/bike/$id/service';
  static const journeys = '/journeys';
  static const journeyNew = '/journeys/new';
  static String journey(String id) => '/journeys/trip/$id';
  static const popular = '/popular';
  static const garmin = '/settings/garmin';
  static const samsung = '/settings/samsung';

  static const public = {splash, login, signup, verify, setupNeeded};

  /// Screens that lead to Home in order; nothing may open on top of them.
  static const beforeHome = {...public, onboarding, permissions};
}

/// Re-runs redirects whenever the auth session changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<Object?>? stream) {
    _sub = stream?.listen((_) => notifyListeners());
  }
  StreamSubscription<Object?>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Any location without a route — including an OAuth return link like
/// `app.repsi.track://login-callback?code=…` handed over by the platform —
/// goes to the splash, which sends the rider to login, onboarding or home.
/// The default error page would be a dead end with no way back.
void goToSplashOnUnknownRoute(
  BuildContext context,
  GoRouterState state,
  GoRouter router,
) => router.go(Routes.splash);

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final refresh = _AuthRefresh(auth?.authChanges());
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    onException: goToSplashOnUnknownRoute,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (auth == null) {
        return loc == Routes.setupNeeded ? null : Routes.setupNeeded;
      }
      final signedIn = auth.currentSession != null;
      if (!signedIn && !Routes.public.contains(loc)) return Routes.login;
      if (signedIn && (loc == Routes.login || loc == Routes.signup)) {
        return Routes.splash;
      }
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: Routes.setupNeeded,
        builder: (_, _) => const SetupNeededScreen(),
      ),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.signup, builder: (_, _) => const SignUpScreen()),
      GoRoute(
        path: Routes.verify,
        builder: (_, s) => VerifyCodeScreen(
          email: s.uri.queryParameters['email'] ?? '',
          isSignUp: s.uri.queryParameters['mode'] == 'signup',
          displayName: s.uri.queryParameters['name'],
        ),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: Routes.permissions,
        builder: (_, _) => const ReadableWidth(child: PermissionsScreen()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.rides,
                builder: (_, _) =>
                    const ReadableWidth(child: RideHistoryScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.groups,
                builder: (_, _) => const ReadableWidth(child: GroupsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.profile,
                builder: (_, _) => const ReadableWidth(child: ProfileScreen()),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.startRide,
        builder: (_, _) => const ReadableWidth(child: StartRideScreen()),
      ),
      GoRoute(path: Routes.liveRide, builder: (_, _) => const LiveRideScreen()),
      GoRoute(
        path: Routes.network,
        builder: (_, _) => const ReadableWidth(child: NetworkStatusScreen()),
      ),
      GoRoute(
        path: '/ride/log/:id',
        builder: (_, s) => ReadableWidth(
          child: EvidenceScreen(rideId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/ride/summary/:id',
        builder: (_, s) => RideSummaryScreen(rideId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/ride/certificate/:id',
        builder: (_, s) => ReadableWidth(
          child: CertificateScreen(rideId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.analytics,
        builder: (_, _) => const ReadableWidth(child: RideAnalyticsScreen()),
      ),
      GoRoute(
        path: Routes.nearby,
        builder: (_, _) => const ReadableWidth(child: NearbyCyclistsScreen()),
      ),
      GoRoute(
        path: Routes.discovery,
        builder: (_, _) => const ReadableWidth(child: GroupDiscoveryScreen()),
      ),
      GoRoute(
        path: '/group/:id',
        builder: (_, s) => LiveGroupScreen(groupId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/group/:id/member/:memberId',
        builder: (_, s) => ReadableWidth(
          child: MemberDetailsScreen(
            groupId: s.pathParameters['id']!,
            memberId: s.pathParameters['memberId']!,
          ),
        ),
      ),
      GoRoute(
        path: '/join/:code',
        builder: (_, s) => ReadableWidth(
          child: JoinGroupScreen(code: s.pathParameters['code']!),
        ),
      ),
      GoRoute(
        path: Routes.share,
        builder: (_, _) => const ReadableWidth(child: LiveSharingScreen()),
      ),
      GoRoute(
        path: Routes.safety,
        builder: (_, _) => const ReadableWidth(child: SafetyCentreScreen()),
      ),
      GoRoute(
        path: Routes.notifications,
        builder: (_, _) => const ReadableWidth(child: NotificationsScreen()),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (_, _) => const ReadableWidth(child: SettingsScreen()),
      ),
      GoRoute(
        path: Routes.privacy,
        builder: (_, _) => const ReadableWidth(child: PrivacySettingsScreen()),
      ),
      GoRoute(
        path: Routes.blocked,
        builder: (_, _) => const ReadableWidth(child: BlockedRidersScreen()),
      ),
      GoRoute(
        path: Routes.about,
        builder: (_, _) => const ReadableWidth(child: AboutScreen()),
      ),
      GoRoute(
        path: Routes.journeys,
        builder: (_, _) => const ReadableWidth(child: JourneysScreen()),
      ),
      GoRoute(
        path: Routes.journeyNew,
        builder: (_, _) => const ReadableWidth(child: JourneyPlanScreen()),
      ),
      GoRoute(
        path: '/journeys/trip/:id',
        builder: (_, s) => ReadableWidth(
          child: JourneyScreen(journeyId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.popular,
        builder: (_, _) => const PopularRoutesScreen(),
      ),
      GoRoute(
        path: Routes.garmin,
        builder: (_, _) => const ReadableWidth(child: GarminScreen()),
      ),
      GoRoute(
        path: Routes.samsung,
        builder: (_, _) => const ReadableWidth(child: SamsungScreen()),
      ),
      GoRoute(
        path: Routes.garage,
        builder: (_, _) => const ReadableWidth(child: GarageScreen()),
      ),
      GoRoute(
        path: Routes.bikeNew,
        builder: (_, _) => const ReadableWidth(child: BikeEditScreen()),
      ),
      GoRoute(
        path: '/garage/bike/:id',
        builder: (_, s) => ReadableWidth(
          child: BikeEditScreen(bikeId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/garage/bike/:id/service',
        builder: (_, s) => ReadableWidth(
          child: BikeServiceScreen(bikeId: s.pathParameters['id']!),
        ),
      ),
    ],
  );
});
