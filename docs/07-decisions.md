# 07 — Architecture decisions

Format: context → decision → consequences. Status: **Accepted**, **Proposed** (needs your call), **Superseded**.

## ADR-001 Server-side group discovery — Accepted
Matching needs every rider's position anyway (for live sharing), PostGIS does radius queries cheaply, and thresholds must be tunable without app releases. On-device BLE discovery rejected (battery, range, privacy). Consequence: discovery only works while online.

## ADR-002 Realtime Broadcast instead of postgres_changes — Accepted
`postgres_changes` evaluates RLS per subscriber per row and doesn't scale for 1 write / 5 s / rider. Broadcast from Edge Functions with private-channel authorization keeps DB load to one upsert per update.

## ADR-003 Background location implementation — Accepted for Stage 4 (device tests pending)
Options:
1. `geolocator` with Android foreground-notification config + iOS background updates. Free, simple. Risk: less control over OEM behaviour and restarts.
2. `flutter_background_geolocation` (Transistor). Most battle-tested, motion-activity detection, built-in persistence. Android release builds need a paid licence; its own SQLite store duplicates Drift.
3. Custom Kotlin FGS + Swift CLLocationManager via platform channels. Full control, most work.

**Default chosen for Stage 4:** option 1 behind `LocationProvider`. Run the 1-hour screen-off test on 3 Android OEMs in week 7. If gaps > 30 s appear that option 1 can't fix, switch to option 3 for Android only.

Stage 4 outcome (2026-12-18): option 1 implemented. Known limits of option 1, accepted for V1: the notification text is static and has no Pause/Finish actions; the location request can't change mid-ride without restarting the foreground service (forbidden from the background on Android 12+), so adaptive cadence is deferred to Stage 10. Both are reasons to move Android to option 3 if field tests also show gaps.

## ADR-004 Client-generated UUIDv7 for rides and points — Accepted
Makes uploads idempotent with `on conflict do nothing`, keeps IDs time-ordered (good index locality), allows offline creation.

## ADR-005 Edge Functions for writes of location data — Accepted (history upload amended by ADR-014)
Single place for validation, rate limiting, privacy zones and broadcast. Reads of own data stay on PostgREST.

## ADR-006 No SIM detection — Accepted
Neither OS lets a normal app choose the data SIM; Android SIM info needs `READ_PHONE_STATE` (extra Play review) and adds no reliability. Network module reports interface + reachability only.

## ADR-007 Auth providers for V1: Google + email OTP — Accepted
Phone OTP needs a paid SMS provider and, in India, DLT registration of sender ID/templates. Add in V1.1 together with SOS SMS, which needs the same setup.

## ADR-008 iOS uses "When In Use" only — Accepted
An active ride started by the user qualifies for background updates under When-In-Use with the blue indicator. Avoids "Always" permission friction and App Store scrutiny.

## ADR-009 Maps provider — Accepted (2026-12-17)
- **Google Maps** (`google_maps_flutter`): familiar, good India coverage; needs a billing-enabled Cloud project and the web share page would use the metered Maps JavaScript API.
- **MapLibre + OSM-based tiles** (`maplibre_gl`): vector tiles, no Google billing; needs a tile provider key.
- **flutter_map + raster tiles** (`flutter_map` 8.x + `latlong2`): pure Dart, no API key, no native SDK setup.

Decision: `flutter_map` with CARTO `dark_all` raster tiles (matches the REPSI dark/flame look) behind the `RepsiMap` widget (`core/widgets/map_view.dart`), so the provider can be swapped without touching screens. Attribution "© OpenStreetMap · © CARTO" is always shown.
Constraint: CARTO basemaps are free for non-commercial use only; before a commercial launch, switch the tile URL to a paid/self-hosted provider (MapTiler, Stadia, or own tiles) — a one-line change in `RepsiMap`. Tests disable tiles via `mapTilesEnabledProvider`.

## ADR-010 SMS provider for SOS — Proposed
MSG91 (India, DLT-friendly) vs Twilio (global, simpler setup, pricier in India). Needed by Stage 7. Until then SOS uses push + native SMS composer fallback.

## ADR-011 Firebase scope — Accepted
FCM (required for push) + Crashlytics. Firebase Analytics deferred (not needed for an MVP; adds consent work).

## ADR-012 Distribution and auth email — Accepted (2026-12-17)
- **Releases:** a `v*` tag (or a manual run with a version) runs `.github/workflows/release.yml`. It creates the GitHub pre-release first, then Android APK (arm/arm64), Windows (installer + portable zip), Linux tar.gz, macOS zip, iOS `.ipa` and web zip build in parallel and each uploads on its own, so a queued macOS runner never blocks the rest (v0.1.0 was lost that way). Version name = tag, build number = run number, `APP_VERSION` dart-define shown in About. Builds use `FLAVOR=prod` with the public URL and publishable key only (`tools/release/write_env.sh`). One-command release: `tools/release/release.ps1`.
- **Signing (preview only):** the Android APK is signed with the debug key; macOS and iOS are unsigned; Windows is unsigned (SmartScreen warning). Before a store release: Play upload keystore via GitHub secrets, Apple Developer account + TestFlight, Windows code-signing certificate.
- **Web:** Vercel project `repsi-track` (Git-connected, root `app/`, Flutter cloned in the install step), production at `repsi-track.vercel.app`; `track.repsi.app` attached and waiting on a DNS CNAME in Cloudflare.
- **Auth email:** code-only (6 digits, no links), branded "REPSI TRACK" templates in `supabase/templates/`. Supabase blocks custom templates and sender name on the free tier unless custom SMTP is configured; SMTP is Resend (`no-reply@repsi.app`, domain verified in Cloudflare), entered by the owner in the dashboard — never in this repo. Setup checklist: `supabase/README.md`.
- **Desktop/web scope:** ride recording is phone-only; desktop and web builds cover account, groups and settings.

## ADR-013 Location permission, in-app updates, imagery — Accepted (2026-12-17)
- **Location permission via geolocator**, not permission_handler: geolocator supports Android, iOS, macOS, Windows and web; permission_handler has no web/desktop location support (crashed the web pre-ride check). permission_handler stays for phone-only notification and battery-optimisation prompts. Every pre-ride check is guarded on its own.
- **Update button:** builds published on GitHub (`DISTRIBUTION=github`) compare `APP_VERSION` with the newest GitHub release and open that platform's download; the web app compares with the deployed `app-version.txt` and offers Reload. Store builds must leave `DISTRIBUTION` unset — Google Play forbids apps updating themselves outside Play.
- **App icon:** owner-supplied cyclist artwork; masters in `design/brand/` (not bundled). Android adaptive icon (foreground + `#FE4E00` background) plus legacy icons.
- **Photos:** six Unsplash-License photos in `app/assets/images/` (720 px, ~550 KB total), credited in About.
- **Auth email:** light theme, logo served from `track.repsi.app/email/`, code in the subject and selectable as one word; generated by `tools/email/build_templates.py`.

## Packages in use (verified on Flutter 3.47.7 stable, Android + iOS)

`flutter_riverpod` 3 (manual providers; codegen optional later), `go_router` 18, `drift` + `drift_flutter` (replaced EOL `sqlite3_flutter_libs`), `supabase_flutter` 2 (publishable key), `geolocator`, `permission_handler` (needs Android compileSdk 37), `connectivity_plus`, `internet_connection_checker_plus`, `battery_plus`, `device_info_plus`, `share_plus`, `uuid` (v7), `logging`, `flutter_map` + `latlong2` (ADR-009), `url_launcher` (tel: links for SOS / emergency contacts), `http` (reads public auth settings to show Google sign-in only when enabled).
Dev: `build_runner`, `drift_dev`, `freezed`, `json_serializable`, `riverpod_generator`.
Still to add when their stage starts: `firebase_core` + `firebase_messaging` + `firebase_crashlytics` (Stage 7), `sensors_plus` (barometer, verify support).
Fonts: IBM Plex Sans (OFL), bundled in `app/assets/fonts` to match the REPSI brand.

## ADR-014 Ride upload as a SQL function, not an Edge Function — Accepted (2026-12-18)
Amends ADR-005 for history upload only. `sync_ride(p_ride, p_points)` is a `security definer` Postgres function called over PostgREST with the rider's JWT.
- **Why:** upload needs validation, ownership, idempotent insert and a rate limit — all expressible in one SQL transaction. It avoids the service-role key entirely (even server-side), has no cold start, and is tested on the real database with `supabase/tests/sync_smoke.sql` (Deno isn't part of the toolchain yet). Groups already follow this pattern (docs/06 → groups).
- **Kept as Edge Functions (ADR-005 still applies):** `live-update` (Realtime broadcast, privacy zones), `share-view` (public, token checks), `sos` (push/SMS).
- **Costs:** no request gzip (PostgREST doesn't decode it) — ~270 KB per riding hour instead of ~110 KB; rate limiting is a per-user counter row (`private.rate_hits`) rather than a gateway limit.
- **Revisit** if upload volume makes the JSON size matter or if uploads need side effects beyond Postgres.

