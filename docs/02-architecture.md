# 02 — System architecture

## Overview

```mermaid
flowchart LR
  subgraph Phone["Flutter app"]
    LP["LocationProvider\n(phone GPS | GPX replay | REPSI HW)"] --> TE["Tracking engine\nfilter + metrics"]
    TE --> DB[("Drift / SQLite\nrides, points, outbox")]
    DB --> SYNC["Sync worker\n(every 30 s; every 4 s while someone watches)"]
    NET["Network monitor"] --> SYNC
    UI["UI (Riverpod)"] --- TE
    UI --- GRP["Group client"]
  end

  subgraph Supabase
    AUTH["Auth"]
    PG[("Postgres + PostGIS\nsync_ride · group_live · groups")]
    RT["Realtime Broadcast"]
    EF["Edge Functions\nshare-view · sos (planned)\ndiscovery-tick (planned)"]
    CRON["pg_cron (planned, Stage 8)"]
  end

  SYNC -->|batched points| PG
  PG -->|newest place, group channel| RT
  RT -->|private group channel| GRP
  GRP -->|group_live: the whole list| PG
  EF --> PG
  CRON -.-> EF
  EF -.->|FCM push| FCM["Firebase Cloud Messaging"]
  EF -.->|SMS| SMS["SMS provider (MSG91/Twilio)"]
  WEB["Public share page\n(static)"] -->|token, polls| EF
```

Dotted lines are planned, not built.

### Two independent pipelines on the phone

1. **Recording pipeline** (never needs network): `LocationProvider → filter → Drift`. Runs inside the Android foreground service / iOS background location session.
2. **Network pipeline** (best-effort): the *sync worker* drains unsynced points from Drift to `sync_ride` in batches, oldest first. There is no second live stream: live links (ADR-019) and the group map (ADR-021) both show the ride's own points, and the worker uploads every 4 s instead of every 30 s while somebody can see them.

If the network disappears, (2) pauses and (1) is unaffected. When it returns, the sync worker catches up and others see the newest point at once.

### Why one function in front of writes

Points could be inserted directly through PostgREST with RLS, but one SQL function (`sync_ride`, ADR-014) gives one place to: validate and clamp values, enforce rate limits, update `live_positions`, broadcast to the right Realtime channels, and apply privacy zones. Reads of your own data (history, profile) go straight through PostgREST + RLS.

### Live fan-out

Realtime **Broadcast**, sent from the database (not `postgres_changes`), for groups only:
- `group:{group_id}:{live_epoch}` — private channel. The policy on `realtime.messages` lets current members listen; nobody can send, because there is no insert policy. `live_epoch` changes whenever somebody leaves, because Realtime checks membership only when a phone joins a channel (ADR-021).
- `user:{user_id}` — planned for Stage 8: discovery suggestions and group events to one user.

Live links don't use Realtime: their page polls `share-view` (ADR-019).

Payloads are small (~250 bytes); see docs/06 → Realtime channels.

## App modules (features)

| Feature | Responsibility | Key services/classes |
|---|---|---|
| `auth` | Sign-in, session, sign-out | `AuthRepository` |
| `profile` | Profile, emergency contacts, privacy settings | `ProfileRepository` |
| `onboarding` | Permission explanations, OEM battery guidance | `PermissionService`, `OemGuide` |
| `tracking` | Location providers, filtering, metrics, background service | `LocationProvider`, `PointFilter`, `MetricsCalculator`, `TrackingService` |
| `ride` | Ride lifecycle, recovery, summary, history | `RideController`, `RideRepository` |
| `sync` | Outbox drain, retry/backoff, faster uploads while somebody watches | `SyncWorker`, `SyncController` |
| `network` | Connectivity + reachability state | `NetworkMonitor` |
| `sharing` | Create / revoke share links | `ShareRepository` |
| `groups` | Groups, membership, live member map, invite links, auto-join, discovery suggestions (Stage 8) | `GroupsRepository`, `GroupLiveController`, `SupabaseGroupLiveApi`, `InviteLinks` |
| `safety` | SOS message, long stop, crash check | `SosController`, `RideWatch`, `CrashDetector`, `CrashGuard` |
| `voice` | Spoken updates | `Speaker`, `VoiceUpdates`, `ride_speech.dart` |
| `routes` | Journeys, popular routes, route following, weather, offline maps | `RouteFollower`, `routeFollowProvider`, `rideWeatherProvider`, `OfflineMapStore` (`core/map`) |

## Folder structure

```
app/lib/
  main.dart                       # bootstrap only: env, Supabase.init, ProviderScope, runApp
  app.dart                        # MaterialApp.router, theme
  core/
    config/      env.dart, flavors.dart
    di/          providers.dart (supabase client, drift db, clock, logger)
    db/          app_database.dart (Drift), tables/
    errors/      failure.dart, result.dart
    logging/
    routing/     router.dart (go_router)
    theme/
    widgets/     big_button.dart, status_strip.dart, ...
    utils/       geo.dart (haversine, bearing), uuid_v7.dart
  features/
    tracking/
      domain/        location_sample.dart, location_provider.dart, point_filter.dart, metrics.dart
      data/          phone_gps_provider.dart, gpx_replay_provider.dart (dev only)
      application/   tracking_service.dart
    ride/
      domain/ data/ application/ presentation/ (start_ride_screen, live_ride_screen, ride_summary_screen, history_screen)
    sync/ network/ sharing/ groups/ safety/ auth/ profile/ onboarding/
  ...
app/android/app/src/main/kotlin/...   # only if native FGS is needed (see ADR-003)
app/ios/Runner/                       # Info.plist background modes, usage strings
```

## The LocationProvider abstraction

```dart
/// One raw fix from any source.
class LocationSample {
  final double lat, lng;
  final double? altitude, speedMps, headingDeg;
  final double accuracyM;
  final DateTime timestampUtc;
  final LocationSource source; // phone, replay, repsiHw
}

abstract interface class LocationProvider {
  LocationSource get source;
  Future<ProviderReadiness> checkReadiness();     // permission, services, hw connected
  Stream<LocationSample> start(TrackingProfile p); // moving vs stationary cadence
  Future<void> stop();
}
```

`TrackingService` depends only on this interface. Future REPSI hardware (BLE or its own cellular uplink) becomes a third implementation; if the hardware uploads by itself, it writes to the same `sync-points` contract with `source = 'repsi_hw'`.

## Screens (V1)

1. Splash / session check
2. Sign in (Google, email OTP) → OTP entry
3. Profile setup
4. Permissions + OEM battery guide
5. Home: big **Start ride**, active group card, recent rides, discovery toggle
6. Live ride: map, 3 big metrics, status strip (tap → details sheet), pause/finish, share, group, SOS
7. Ride summary
8. History (list + detail)
9. Group: live map + member list, invite, leave
10. Discovery suggestion sheet (modal, from push or in-ride)
11. Share link management
12. Safety centre: emergency contacts, SOS test
13. Settings: privacy (discovery, privacy zones, share defaults), units, account
14. Public share page (web)
