# 08 — Testing strategy and roadmap

## Test layers

| Layer | Tool | What |
|---|---|---|
| Unit (Dart) | `flutter test` | `PointFilter`, `MetricsCalculator`, haversine/bearing, cadence switching, sync backoff, recovery logic |
| Drift | in-memory Drift | outbox ordering, inflight → pending reset, ack handling, no-delete-before-ack |
| Widget | `flutter test` | live ride screen states (offline, GPS lost, paused), permission screens |
| Integration (app) | `integration_test` + `GpxReplayProvider` | full ride start→offline→reconnect→finish against local Supabase |
| DB | SQL smoke tests in `supabase/tests/*_smoke.sql` (throwaway users, clean up after themselves); pgTAP is not set up yet. GitHub runs them all on a throwaway Supabase at every push that changes `supabase/` (`.github/workflows/server.yml`), and asks `share-view` and `certificate-view` over HTTP (`functions_check.sh`) | RLS: user A cannot read B's rides/points/live position; non-member cannot join group channel; anon has no access; hidden start zone; limits |
| Ride import | `flutter test test/features/imports` | FIT and GPX readers on hand-built files (records, compressed timestamps, no-fix points, pauses, time zones, zip, bad files), import into Drift, duplicates, not a bike ride |
| GPS accuracy | `flutter test test/features/tracking/gps_accuracy_test.dart` | Measured distance against the true one with simulated GPS error, riding and standing still |
| During a ride | `flutter test test/features/safety test/features/routes test/features/bikes test/core/offline_map_test.dart` | Following a route (off it, back on it, out and back), spoken updates, long stop, crash check, SOS text and links, weather, saving a map (limits, broken download), service reminders, use without internet |
| Edge Functions | Deno tests | idempotent sync, token validation, rate limits, privacy-zone trimming |
| Discovery | `tools/gpx-replay` scenarios (doc 05) | matching correctness, no flicker, lifecycle timeouts |
| Field | real phones on a bike | see matrix below |

## Field test matrix (minimum)

Devices: 1 Xiaomi/Redmi, 1 Samsung, 1 Vivo/Oppo/Realme, 1 Pixel or Motorola, 1 iPhone. Include a dual-SIM phone.

| # | Scenario | Pass condition |
|---|---|---|
| 1 | 60 min ride, screen off, phone in pocket/mount | no gap > 10 s in points; battery ≤ 8 %/h |
| 2 | Airplane mode for 10 min mid-ride | points recorded; all synced within 1 min of reconnect; server count = local count |
| 3 | Wi-Fi → mobile data switch | live updates continue; no duplicates |
| 4 | Manually switch data SIM mid-ride | brief offline, then recovery |
| 5 | Swipe app away (Android) / force-quit (iOS) | Android: FGS keeps recording or recovery on relaunch; iOS: recovery prompt |
| 6 | Revoke location permission mid-ride | ride auto-pauses, clear warning |
| 7 | Battery saver on | documented behaviour per OEM |
| 8 | 3 riders same road, discovery on | suggestion within ~90 s; group forms on accept |
| 9 | 2 riders opposite direction | no suggestion |
| 10 | Rider enters tunnel / underpass | offline → active, stays in group |
| 11 | Share link opened on another phone's browser | position ≤ 10 s old; revoke works instantly |
| 12 | Expired / guessed token | "no longer available", nothing leaked |
| 13 | SOS on Android and iPhone, with 2 contacts, with and without internet | SMS app opens with both contacts and the text; the live link opens on another phone |
| 14 | Distance accuracy, measured 10 km loop | within 3 % of reference device |
| 15 | Record attempt, 48 h on the rider's own phone and power bank, screen off, next to a GPS computer; include a reboot, location off/on and an overnight stop | no gap > 2 min except the planned ones; distance within 3 %; GPX opens in another app, KML in Google Earth. **Required before anyone relies on it for a record** |
| 16 | Follow a route for 20 km, screen off part of the time; leave it on purpose twice; ride an out-and-back | km to go falls steadily; warned within about 30 s; no false warning on the route |
| 17 | Spoken updates with the phone in a pocket, screen off, with and without music; iPhone too | each mark spoken once; music comes back; recording has no gap |
| 18 | Stand still for the time set for the long stop, screen off | notification comes; "I'm OK" closes it |
| 19 | Save a journey's map, airplane mode, ride part of it; also reopen the app without internet | map with streets and names shows along the route |
| 20 | Crash check: 5 rides on bad roads with it on; then the phone in a padded bag dropped from hand height right after rolling at over 14 km/h | at most 1 false question in 5 rides; the drop is noticed. **Required before the word "trial" goes** |
| 21 | "Will I make it?": follow a route of 30 km or more with the phone under 50 %, screen on; once finishing after sunset | arrival within 10 % of the time left, looked at halfway; the battery warning comes before it runs out; each warning once |
| 22 | Road notes: mark two places, finish; another phone rides the same road in airplane mode after loading them, screen off | heard 200 to 300 m before, once; nothing shown within 300 m of the first phone's start and finish |
| 23 | Group signals: two phones in a group, both in pockets with the screen off; then one in airplane mode for 3 minutes | heard within about 20 s; after airplane mode heard with its age |
| 24 | Live page with arrival and battery on another phone; finish with and without "reached safely" | times match the app; the sentence is there an hour later, without a place; the other link is gone |

Record each run in `docs/field-tests/YYYY-MM-DD-<device>.md` (device, OS, settings, result, GPX export).

## Roadmap (24 weeks)

| Stage | Weeks | Deliverable | Exit criteria |
|---|---|---|---|
| 1 Architecture | 1–2 | These docs | Proposed ADRs (003, 009, 010) decided |
| 2 Project setup | 3 | Flutter skeleton, flavors (dev/prod), Riverpod, Drift, go_router, theme, CI (`analyze` + `test`), local Supabase | App runs on Android + iOS; CI green |
| 3 Backend core | 4–5 | Migrations, RLS, pgTAP tests, Auth (Google + email OTP), profiles | pgTAP RLS suite passes |
| 4 Tracking engine | 6–8 | LocationProvider, filter, metrics, Drift storage, live ride screen, Android FGS, iOS bg | Field tests 1, 6, 14 pass on 2 devices |
| 5 Offline + sync | 9–10 | Sync worker, network monitor, recovery, history + summary | Field tests 2, 3, 4, 5 pass |
| 6 Live sharing | 11–12 | save_share, share-view, public web page (ADR-019); shipped in v0.1.7 | Field tests 11, 12 pass |
| 7 Groups | 13–14 | invite links, live group map over `sync_ride` and Realtime, lifecycle (ADR-021) | 3-phone manual group ride works (still to do; tried with two simulated riders on an emulator) |
| 8 Discovery | 15–17 | discovery-tick, suggestions, gpx-replay tool + scenarios | All replay scenarios pass; field test 8, 9 |
| 9 Safety | 18–19 | Emergency contacts, SOS (through the SMS app, ADR-032), long stop, crash check (trial) | Field tests 13, 18, 20 |
| 10 Hardening | 20–21 | Security review, perf, battery tuning, OEM guides | Field test 1 passes on all 5 devices |
| 11 Release | 22–24 | Play internal testing + TestFlight, store listings, background-location declarations, privacy policy | Builds installable by testers |

Stages 4–5 are the critical path; if they slip, cut from stage 9 (SMS → push-only) and stage 8 (fewer scenarios), not from tracking reliability.

## Store compliance checklist (start in Stage 2, finish in Stage 11)

- **Google Play: everything is in docs/09.**
- Play Console: foreground-service type declaration (location) with video of the user-initiated ride; Data safety form (precise location, shared with group/share viewers); prominent disclosure screen before location permission.
- App Store: purpose strings, background mode justification, privacy nutrition label, account deletion in-app.
- Privacy policy covering location sharing, retention (doc 03), and deletion.
