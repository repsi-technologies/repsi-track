# 02 — System architecture

## Overview

```mermaid
flowchart LR
  subgraph Phone["Flutter app"]
    LP["LocationProvider\n(phone GPS | GPX replay | REPSI HW)"] --> TE["Tracking engine\nfilter + metrics"]
    TE --> DB[("Drift / SQLite\nrides, points, outbox")]
    DB --> SYNC["Sync worker"]
    NET["Network monitor"] --> SYNC
    TE --> LIVE["Live publisher"]
    NET --> LIVE
    UI["UI (Riverpod)"] --- TE
    UI --- GRP["Group client"]
  end

  subgraph Supabase
    AUTH["Auth"]
    PG[("Postgres + PostGIS")]
    RT["Realtime Broadcast"]
    EF["Edge Functions\nsync-points · live-update · share-view\ngroups · sos · discovery-tick"]
    CRON["pg_cron (every 15 s)"]
  end

  SYNC -->|batched points| EF
  LIVE -->|latest position| EF
  EF --> PG
  EF -->|broadcast| RT
  RT -->|group/share channels| GRP
  CRON --> EF
  EF -->|FCM push| FCM["Firebase Cloud Messaging"]
  EF -->|SMS| SMS["SMS provider (MSG91/Twilio)"]
  WEB["Public share page\n(static)"] -->|token| EF
  RT --> WEB
```

### Two independent pipelines on the phone

1. **Recording pipeline** (never needs network): `LocationProvider → filter → Drift`. Runs inside the Android foreground service / iOS background location session.
2. **Network pipelines** (best-effort): 
   - *Sync worker* drains unsynced points from Drift to `sync-points` in batches.
   - *Live publisher* sends the newest point to `live-update` at most every 5 s while the rider is sharing or in a group.

If the network disappears, (2) pauses and (1) is unaffected. When it returns, the sync worker catches up oldest-first and the live publisher sends only the newest point (stale live positions are pointless).

### Why Edge Functions in front of writes

Points could be inserted directly through PostgREST with RLS, but a function gives one place to: validate and clamp values, enforce rate limits, update `live_positions`, broadcast to the right Realtime channels, and apply privacy zones. Reads of your own data (history, profile) go straight through PostgREST + RLS.

### Live fan-out

Realtime **Broadcast** (not `postgres_changes`):
- `group:{group_id}` — private channel; Realtime authorization policy allows only current members.
- `share:{share_id}` — the share page gets a short-lived JWT from `share-view` scoped to this one channel.
- `user:{user_id}` — private, for discovery suggestions and group events to one user.

Payload is small: `{rider, lat, lng, speed, heading, accuracy, ts, status}` (~150 bytes).

## App modules (features)

| Feature | Responsibility | Key services/classes |
|---|---|---|
| `auth` | Sign-in, session, sign-out | `AuthRepository` |
| `profile` | Profile, emergency contacts, privacy settings | `ProfileRepository` |
| `onboarding` | Permission explanations, OEM battery guidance | `PermissionService`, `OemGuide` |
| `tracking` | Location providers, filtering, metrics, background service | `LocationProvider`, `PointFilter`, `MetricsCalculator`, `TrackingService` |
| `ride` | Ride lifecycle, recovery, summary, history | `RideController`, `RideRepository` |
| `sync` | Outbox drain, retry/backoff, live publisher | `SyncWorker`, `LivePublisher` |
| `network` | Connectivity + reachability state | `NetworkMonitor` |
| `sharing` | Create / revoke share links | `ShareRepository` |
| `groups` | Groups, membership, live member map, discovery suggestions | `GroupRepository`, `GroupLiveChannel` |
| `safety` | SOS, warnings | `SosService`, `RideWarnings` |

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
