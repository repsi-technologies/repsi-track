# 07 — Architecture decisions

Format: context → decision → consequences. Status: **Accepted**, **Proposed** (needs your call), **Superseded**.

## ADR-001 Server-side group discovery — Accepted
Matching needs every rider's position anyway (for live sharing), PostGIS does radius queries cheaply, and thresholds must be tunable without app releases. On-device BLE discovery rejected (battery, range, privacy). Consequence: discovery only works while online.

## ADR-002 Realtime Broadcast instead of postgres_changes — Accepted
`postgres_changes` evaluates RLS per subscriber per row and doesn't scale for 1 write / 5 s / rider. Broadcast from Edge Functions with private-channel authorization keeps DB load to one upsert per update.

Amended by ADR-021 (2026-12-19): the broadcast is sent from the database (`realtime.send`), not from an Edge Function. Live links don't use Realtime at all (ADR-019).

## ADR-003 Background location implementation — Accepted for Stage 4 (device tests pending)
Options:
1. `geolocator` with Android foreground-notification config + iOS background updates. Free, simple. Risk: less control over OEM behaviour and restarts.
2. `flutter_background_geolocation` (Transistor). Most battle-tested, motion-activity detection, built-in persistence. Android release builds need a paid licence; its own SQLite store duplicates Drift.
3. Custom Kotlin FGS + Swift CLLocationManager via platform channels. Full control, most work.

**Default chosen for Stage 4:** option 1 behind `LocationProvider`. Run the 1-hour screen-off test on 3 Android OEMs in week 7. If gaps > 30 s appear that option 1 can't fix, switch to option 3 for Android only.

Stage 4 outcome (2026-12-18): option 1 implemented. Known limits of option 1, accepted for V1: the notification text is static and has no Pause/Finish actions; the location request can't change mid-ride without restarting the foreground service (forbidden from the background on Android 12+), so adaptive cadence is deferred to Stage 10. Both are reasons to move Android to option 3 if field tests also show gaps.

Amended 2026-12-18: geolocator's service is only bound to the Flutter engine, so it ended when the app was swiped away. Instead of moving to option 3, the engine is kept alive while a ride records (`RideFlutterFragment`, docs/04). iOS has no equivalent: a force-quit ends location updates, and recovery on launch applies.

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
Amended 2026-12-18: CARTO now requires an API key (keyless requests get an "API key required" placeholder tile; terms in force for everyone since 1 Dec 2026). Free tiers: non-commercial up to 5M tile requests/month, commercial up to 1M/month, paid plans above that; attribution required; no proxying, device caching ≤ 30 days. The key is requested by the project owner (email sign-up at carto.com/basemaps/apikey) and passed as `MAP_TILES_KEY` (env/dev.json locally, the `MAP_TILES_KEY` repository secret for releases, a Vercel environment variable for the web build). It is a public client key that ships in every build, so restrict it to our app and domains in the CARTO dashboard. Tile URL: `basemaps.cartocdn.com/rastertiles/dark_all/{z}/{x}/{y}.png?key=…`. Builds without a key use OpenStreetMap (below).
Amended 2026-12-18 (second): **a build without a key now shows OpenStreetMap's own tiles** instead of an empty grid, which riders read as a broken map. `MapTileSource.forKey` picks the source: key → CARTO dark, no key → `tile.openstreetmap.org`, darkened on the device with a colour matrix (`MapTileSource.night`). OSM's tile policy allows this for light use only and can block an app without notice: we send an app-specific User-Agent, show "© OpenStreetMap contributors", keep flutter_map's built-in caching and never prefetch. **Before a public launch, set `MAP_TILES_KEY` (or move to a paid or self-hosted source).**
Amended 2026-12-18 (third): **a build uses the CARTO key only after checking it.** v0.1.4 shipped a key that CARTO doesn't accept; CARTO answers such a key with "API KEY REQUIRED" pictures and a normal 200, so the map was unreadable while every check passed. `tools/release/write_env.sh` now asks for two different places with the key: two different pictures → CARTO; the same picture, or a refusal → no key, so the app shows OpenStreetMap and the build log says why. The key must be a Basemaps key from carto.com/basemaps/apikey, not a CARTO account token. A website-only restriction makes the installed apps fall back to OpenStreetMap, because they send no site address. On the web we send no custom User-Agent: OSM's server doesn't permit that header from other sites.
Amended 2026-12-19: **the main map is now drawn on the device from vector data.** Riders said the map looked poor when zoomed out: ready-made dark pictures keep every small road as grey noise and blur between zoom levels.
- **Source:** OpenFreeMap (`tiles.openfreemap.org`), free, no key, no request limits, commercial use allowed, no uptime guarantee. Data © OpenMapTiles, © OpenStreetMap contributors; the credit is always shown.
- **Style:** our own, `app/assets/map/repsi_dark.json`. Zoomed out it shows only countries, cities and main roads; small streets and paths appear as you come closer. The public live page uses the same file.
- **Drawing:** `flutter_mapigrade` (with `mapigrade`, MapLibre Native) as a `flutter_map` layer, so `RepsiMap` and every screen stayed the same. `vector_map_tiles` was considered and left out: discontinued.
- **Where it can't run** (Android 9 and older, Windows, Linux, phone browsers) the raster tiles described above stay in use, with the route drawn by `flutter_map`. The same happens if the engine fails, or draws nothing within 10 s: it also draws the route, and a ride without its line is worse than a plain map.
- **Found while testing:** with `FlutterFragmentActivity` (needed by `health`, ADR-016) Flutter attaches after Android's "activity started" message. The map plugin then believed the app was hidden and drew nothing on every fresh start. `MainActivity` now attaches the Flutter fragment in `onCreate`, as `FlutterActivity` does.

## ADR-010 SMS provider for SOS — Proposed
MSG91 (India, DLT-friendly) vs Twilio (global, simpler setup, pricier in India). Needed by Stage 9. Until then SOS uses push + native SMS composer fallback.
Amended 2026-12-25: SOS shipped without a provider (ADR-032): the rider sends the SMS from their own phone. A provider is only needed for messages that go out by themselves, for example after a crash nobody answers. That stays open: it costs money, needs DLT registration in India and somebody to answer for it.

## ADR-011 Firebase scope — Accepted
FCM (required for push) + Crashlytics. Firebase Analytics deferred (not needed for an MVP; adds consent work).

## ADR-012 Distribution and auth email — Accepted (2026-12-17)
- **Releases:** a `v*` tag (or a manual run with a version) runs `.github/workflows/release.yml`. It creates the GitHub pre-release first, then Android APK (arm/arm64), Windows (installer + portable zip), Linux tar.gz and web zip build in parallel and each uploads on its own, so a slow runner never blocks the rest. iOS and macOS are not released (owner's decision, 2026-12-18, from v0.1.6): nobody uses those files yet, and GitHub often had no Mac runner free, which marked v0.1.1, v0.1.4 and v0.1.5 as failed. The iOS and macOS projects stay in the repo, but no CI builds them, so build both before relying on them again. Version name = tag, build number = run number, `APP_VERSION` dart-define shown in About. Builds use `FLAVOR=prod` with the public URL and publishable key only (`tools/release/write_env.sh`). One-command release: `tools/release/release.ps1`.
- **Signing:** from v0.1.7 the Android APK is signed with the permanent key (ADR-020); Windows is unsigned (SmartScreen warning). Before a store release: Play App Signing with this key, Apple Developer account + TestFlight, Windows code-signing certificate.
- **Web:** Vercel project `repsi-track` (Git-connected, root `app/`, Flutter cloned in the install step), production at `repsi-track.vercel.app`; `track.repsi.app` attached and waiting on a DNS CNAME in Cloudflare.
- **Auth email:** code-only (6 digits, no links), branded "REPSI TRACK" templates in `supabase/templates/`. Supabase blocks custom templates and sender name on the free tier unless custom SMTP is configured; SMTP is Resend (`no-reply@repsi.app`, domain verified in Cloudflare), entered by the owner in the dashboard — never in this repo. Setup checklist: `supabase/README.md`.
- **Desktop/web scope:** ride recording was phone-only; the website records too since ADR-024.

## ADR-013 Location permission, in-app updates, imagery — Accepted (2026-12-17)
- **Location permission via geolocator**, not permission_handler: geolocator supports Android, iOS, macOS, Windows and web; permission_handler has no web/desktop location support (crashed the web pre-ride check). permission_handler stays for phone-only notification and battery-optimisation prompts. Every pre-ride check is guarded on its own.
- **Update button:** builds published on GitHub (`DISTRIBUTION=github`) compare `APP_VERSION` with the newest GitHub release and open that platform's download; the web app compares with the deployed `app-version.txt` and offers Reload. Store builds must leave `DISTRIBUTION` unset — Google Play forbids apps updating themselves outside Play.
- **App icon** (redrawn 2026-12-19): flat vector drawing of the owner with their road bike, traced from the owner's photo, in REPSI black, white and flame `#F15A24` plus a skin tone. It replaced the illustrated icon used since v0.1.3. Masters in `design/brand/` (not bundled): `app_icon.svg`, and `app_icon_small.svg` (thicker bike, no jersey stripes) for 48 px and below and the favicon. On Android (foreground + `#F15A24` background) and in the web maskable icons the whole figure fits inside the safe circle, so round icons never cut the wheels.
- **Photos:** six Unsplash-License photos in `app/assets/images/` (720 px, ~550 KB total), credited in About.
- **Auth email:** light theme, logo served from `track.repsi.app/email/`, code in the subject and selectable as one word; generated by `tools/email/build_templates.py`.

## Packages in use (verified on Flutter 3.47.7 stable, Android + iOS)

`flutter_riverpod` 3 (manual providers; codegen optional later), `go_router` 18, `drift` + `drift_flutter` (replaced EOL `sqlite3_flutter_libs`), `supabase_flutter` 2 (publishable key), `geolocator`, `permission_handler` (needs Android compileSdk 37), `connectivity_plus`, `internet_connection_checker_plus`, `battery_plus`, `device_info_plus`, `share_plus`, `uuid` (v7), `logging`, `flutter_map` + `latlong2` (ADR-009), `wakelock_plus` (keeps the screen on during a ride, ADR-018), `url_launcher` (tel: links for SOS / emergency contacts), `http` (reads public auth settings to show Google sign-in only when enabled), `flutter_mapigrade` (vector map, ADR-009), `google_sign_in` 7 (Google's account sheet on Android, ADR-020), `crypto` (hash of a link's secret and of the sign-in nonce), `shared_preferences` (riding preferences on this phone), `app_links` 7 (opens group invite links; it was already in the app through `supabase_flutter`, ADR-021), `image_picker` 1.2 (flutter.dev; a photo of the rider's bike from the gallery or camera, Android, iOS and web, ADR-026), `file_selector` 1.1 (flutter.dev; picks a FIT file to import, Android, iOS and web, ADR-028).
Dev: `build_runner`, `drift_dev`, `freezed`, `json_serializable`, `riverpod_generator`, `fake_async` (tests of timers).
Still to add when their stage starts: `firebase_core` + `firebase_messaging` + `firebase_crashlytics` (Stage 8, push), `sensors_plus` (barometer, verify support).
Fonts: IBM Plex Sans and Sofia Sans Extra Condensed (both OFL), bundled in `app/assets/fonts` (ADR-017).

## ADR-014 Ride upload as a SQL function, not an Edge Function — Accepted (2026-12-18)
Amends ADR-005 for history upload only. `sync_ride(p_ride, p_points)` is a `security definer` Postgres function called over PostgREST with the rider's JWT.
- **Why:** upload needs validation, ownership, idempotent insert and a rate limit — all expressible in one SQL transaction. It avoids the service-role key entirely (even server-side), has no cold start, and is tested on the real database with `supabase/tests/sync_smoke.sql` (Deno isn't part of the toolchain yet). Groups already follow this pattern (docs/06 → groups).
- **Kept as Edge Functions (ADR-005 still applies):** ~~`live-update`~~ (dropped by ADR-021), `share-view` (public, token checks), `sos` (push/SMS).
- **Costs:** no request gzip (PostgREST doesn't decode it) — ~270 KB per riding hour instead of ~110 KB; rate limiting is a per-user counter row (`private.rate_hits`) rather than a gateway limit.
- **Revisit** if upload volume makes the JSON size matter or if uploads need side effects beyond Postgres.

## ADR-015 Opt-in auto-join — Accepted (2026-12-18)
Riders asked for groups to form by themselves when people ride together. Amends the V1 rule "auto-join is off".
- **Decision:** auto-join exists, but only as a second opt-in on top of discovery (`profiles.auto_join_nearby`, off by default), and only into groups that allow it (`cycling_groups.accepts_auto_join`). The rider is told on the live ride screen and can leave in one tap; leaving stops auto-join for the rest of that ride. Rules and thresholds: docs/05 → Auto-join.
- **Why opt-in twice:** joining a group shows precise positions to strangers. Discovery alone only shares a first name and a rough distance, so it can't imply this.
- **V1 shape:** a `security definer` SQL function (`auto_join_nearby`, same pattern as ADR-014) that the app calls every 30 s while recording; it matches on the `ride_points` sync already uploads. No new package, no Edge Function, no service-role key.
- **Costs / limits:** a match can lag up to ~1 min (30 s upload + 30 s check); it scans recording rides without a spatial index, fine for hundreds of riders. Tells riders in the app only (no push yet).
- **Revisit** in Stage 8: move the rules onto `live_positions` + `discovery-tick` (pg_cron, GiST index) and add FCM push for the "you joined" notice.

## ADR-016 Watch data through the phone's health store — Accepted (2026-12-18)
Riders asked for Garmin watch data. Garmin's own Health/Activity API needs a business approval and a server integration; instead REPSI reads what Garmin Connect already shares with the phone.
- **Decision:** read **heart rate only**, on demand, from Health Connect (Android) / Apple Health (iOS) for the ride's time window, and show average and max on the ride summary. Nothing is stored or uploaded; nothing is written back.
- **What Garmin shares (checked 2026-12-18):** Android, after each workout: heart rate, distance, elevation, calories, cycling cadence — not HRV, VO2 max or running power. iOS: workouts without the GPS route, and only min/max heart rate for workouts (all-day heart rate does sync). So the iOS numbers are coarse; Android is the main target.
- **Package:** `health` ^14.0.0 (carp.dk, verified publisher, MIT, 150 pub points; Flutter ≥ 3.44, Android API 26+, iOS 15+; uses the Health Connect client 1.2.0-alpha). Fits our existing build (AGP 9.1, Gradle 9.3.1, compileSdk 37). Requires `MainActivity : FlutterFragmentActivity`.
- **Permissions:** Android `android.permission.health.READ_HEART_RATE` only, plus the Health Connect rationale intent-filter and `ViewPermissionUsageActivity` alias. Health Connect only returns data from 30 days before the permission was first granted (no `READ_HEALTH_DATA_HISTORY`).
- **Before a store release:** Play Console Health Connect declaration (and the privacy policy it links to); on iOS, enable the HealthKit capability in Xcode with the Apple developer account — until then iOS reports "unsupported" and the card stays hidden.
- **Revisit** if riders want live heart rate during the ride (BLE heart-rate strap/watch broadcast is the supported route, not the health store, which only fills in after the watch syncs).

## ADR-017 Visual direction: sports brand, not dashboard — Accepted (2026-12-18)
The first UI (rounded bordered cards, gradients, glows, icon boxes, tracked-out capitals) looked generated. The owner asked for an Adidas/Nike level of finish.
- **Colour:** true black and white; photos bring the colour. Flame orange marks only what is live, current or on the route (recording, today's bar, the route line, your own dot), never a button or decoration. Amber and red mean "needs attention"; anything that is fine has no colour. No green.
- **Type:** Sofia Sans Extra Condensed (OFL, variable, tabular figures) for headlines, numbers and buttons; IBM Plex Sans in sentence case for everything you read. At most one all-capitals headline per screen.
- **Layout:** left-aligned, edge to edge, lists split by thin lines (`DividedColumn`); no stacks of cards, no entrance animations. Plain pages stop at 760 px (`ReadableWidth`, applied in the router). The live ride screen puts the numbers beside the map when the phone is sideways.
- **Signature:** the slash from the REPSI logo (`SlashMark`) marks "now": the selected tab, a ride being recorded, the current step.
- **Honest controls:** anything not built yet uses `ComingLaterTile` ("Not available yet"), never a switch that does nothing.
- Screen tests run every screen at five sizes, including large system text and landscape (`test/features/screens_smoke_test.dart`).

## ADR-018 Keep the screen on during a ride: `wakelock_plus` — Accepted (2026-12-18)
- **Why a package:** it sets Android's `FLAG_KEEP_SCREEN_ON` / iOS's `isIdleTimerDisabled`, needs no permission, and covers web and desktop too. Maintained by Flutter Community; 1.8.0 targets Flutter 3.47.
- **Rule:** on only while the live ride screen is open, the ride is recording and the rider's "Keep screen on" switch is on. Off when paused, finished or left. Asked for again when the app returns, because Android can rebuild the screen. A failure is logged and never touches recording.

## ADR-019 Live share links: the phone makes the link, the page polls — Accepted (2026-12-19)
Riders want to share at once: one tap, no waiting, also without signal. Replaces the earlier plan of a `shares` Edge Function plus Realtime channels.
- **The phone makes the token** (256 random bits) and sends the server only its SHA-256. The link is ready before the server knows it; the app registers it as soon as it can and, if needed, uploads the ride first. A database leak reveals no links.
- **The secret sits after `#`** in `https://track.repsi.app/live/#…`. Browsers don't send that part to a web server, so it isn't in access logs or referrers.
- **The page polls** the `share-view` Edge Function every few seconds instead of opening a Realtime channel. One door to guard (hash, expiry, revocation, privacy zone and rate limits in one SQL function), stopping a link takes effect at the next look, and no token for a channel outlives the link. Cost: one small request per viewer every few seconds.
- **Points are the ride's own.** No second live stream: while a link is on, the normal upload runs every 4 s. Offline stretches fill in later by themselves.
- **Privacy:** nothing within the rider's privacy zone of the start is ever sent, nor of the end once the ride is over. First name only, and name, numbers and trail can each be turned off.
- **Ends** with the ride (default), after 1, 4 or 24 hours, or when the rider stops it.
- **Revisit** if many people watch one ride (then cache or broadcast), and when group maps bring Realtime in anyway.

## ADR-020 Google sign-in with the account sheet, and one permanent signing key — Accepted (2026-12-19)
On phones "Continue with Google" opened a browser page that named the Supabase server's address, which looked untrustworthy, and the app stayed on its loading screen after coming back.
- **Android:** Google's own account sheet over the app (`google_sign_in` 7, Credential Manager). The ID token goes to Supabase (`signInWithIdToken`) with a nonce. No browser and no server address. If the sheet isn't available (no Play services, no Google account, a build Google doesn't know) the browser flow still works.
- **Web and desktop** keep the browser flow. There Google shows the Supabase address unless the project gets a custom auth domain (paid Supabase add-on).
- **Signing key:** Google recognises the app by package name and signing certificate, so every release must use the same key. Earlier releases were signed with a throwaway key that differed per build, which also made Android refuse updates. From v0.1.7 one permanent key signs all APKs. The owner holds it; CI gets it from two repository secrets and checks the result's certificate (README → Releasing). Moving to it costs every rider **one uninstall**.
- **The freeze:** the returning sign-in was announced while nothing was listening, because Riverpod pauses providers without listeners. The router now listens for the whole life of the app (`google_return_test.dart`).

## ADR-021 Group members see each other through their rides' own uploads — Accepted (2026-12-19)
Stage 7: members of a group see each other move on the map. The earlier plan was a second stream from the phone to a `live-update` Edge Function, with a cron job to tidy up.
- **One stream.** `sync_ride` already brings every point to the server, so it also moves the rider on the group map: it updates one row in `live_positions` and broadcasts it on the group's private Realtime channel. No Edge Function, no service-role key, no cron job, and no second clock on the phone that could disagree with the first. Same idea as ADR-019.
- **The server sets the pace.** Its answer says whether anyone is there to see the rider (`followed`). Uploads run every 4 s only while another member rides or has the map open, else every 30 s as before. In a group the phone gets in touch even when standing still, so silence always means "no signal".
- **A list and a channel.** `group_live` returns the whole picture, the channel only changes to it. Whatever the channel misses, the next picture (at the latest 30 s later) repairs, which makes reconnecting simple. A channel the server refuses is opened anew by the app, after 5 s and then less often (docs/05).
- **Who may listen** is decided by a policy on `realtime.messages`: current members, on the exact channel name. There is no policy for sending, so nobody can put another rider on the map. Realtime checks membership only when a phone joins a channel, so the channel gets a new name (`live_epoch`) each time someone leaves; an ex-member's phone then hears nothing more.
- **Privacy zone on the server.** Within it no place is written to `live_positions` or sent, only "hidden". When the ride ends, the place is deleted at once, so nobody is left pointing at a front door. The zone is measured from the ride's first uploaded point, as for live links.
- **Nobody is removed for being silent**, and groups don't close on their own. Offline after 60 s; the last place stays for 2 hours. This replaces the 15 and 30 minute rules of docs/05.
- **Distance is measured from you**, not from the leader as first planned, and in a straight line: "350 m away" is what a rider looks for.
- **Invite links** (`https://track.repsi.app/g/#CODE`) never join by themselves. The rider first reads who will see what, then taps Join.
- **`join_group` answers `null` for a wrong code** and allows 10 tries a minute, because a code now opens live places. App versions up to v0.1.7 show a general error for a wrong code instead of "No group with that code".
- **Costs:** every place counts as one Realtime message per group plus one per phone that listens. Ten riders who all watch the map for two hours make about 200,000; the free plan includes 2 million a month. Uploading every 4 s for a whole ride uses more battery than every 30 s; not measured yet (field test 1).
- **Limits:** a place goes to every active group the rider is in, not to one chosen for the ride. Someone blocked during a ride still sees the group until one of the two leaves; there is no screen for blocking yet. What was broadcast stays in Supabase's `realtime.messages` for 3 days, readable only by current members.
- **Revisit** if groups grow beyond some 20 riders, or if battery tests show the faster uploads cost too much.

## ADR-022 Record attempts: a clock that never stops, a log, and GPX/KML files — Accepted (2026-12-19)
A rider wants to use the app for a Guinness World Records attempt, Kashmir to Kanyakumari (about 3,600 km; the listed record is 8 days 1 h 39 min). The rules they were sent ask for GPS tracking of the whole journey, `.kml` or `.gpx` files with timestamped points, and total elapsed time with nothing deducted.
- **A switch on the start screen**, not a separate mode: `local_rides.attempt` holds the name. Such a ride has no Pause and no Discard, shows time since the start, and is only offered for finishing after 48 h without a fix (ordinary rides: 6 h).
- **Recording doesn't pause itself** when location fails. See docs/04 → Record attempts.
- **The log** (`local_log_entries`): checkpoint, break, incident, witness. Time, place and distance are taken at the tap. No place is saved without a current GPS signal. Entries can't be edited or deleted: it is evidence.
- **Export** works offline, during the ride too, for any ride on this phone: GPX 1.1, KML 2.2 (`gx:Track`, a time for every point) and a log book as CSV. Made from the stored points, never from the smoothed map line. Gaps of 2 minutes or more split the track and are listed; nothing is filled in.
- **No hidden zone in the files.** They are the rider's own, and need the exact start and finish; the screen says so.
- **Limits:** the log is only on the phone until it is exported. Witness signatures, photos and video are up to the rider. The rules say "accurate, professional GPS tracking device": whether a phone counts is for the record organisation to decide, so the app advises asking first and carrying a second tracker.
- **Revisit:** uploading the log, and the server's route line for rides of this length (`sync_ride` rebuilds it from all points on every batch after the finish; not tested with 300,000).

## ADR-023 What Google Play requires: deleting, blocking, reporting, battery — Accepted (2026-12-19)
The steps and form answers are in docs/09.
- **Delete account** in the app and by email (`/delete-account/`). `delete_my_account()` deletes the row in `auth.users`; everything else follows by cascade. A trigger hands groups over to the member who joined first, or deletes them if nobody is left. Before this, deleting a rider who had made a group failed. The phone's copy goes only after the server has confirmed.
- **Block = no shared group.** Members of a group see each other's place over one common channel, so one rider can't be filtered out for another. A block therefore ends the groups the two share: the leader takes the other rider out, anyone else leaves. Joining again is refused for as long as the block stands.
- **Report** goes through `report_rider()`: only about someone from the same group, 20 a day. Reports are read in the Supabase dashboard; there is no admin screen.
- **Battery:** `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` is gone. Play allows that one-tap prompt only where an app's core function breaks without it, and refuses many. The app opens its own settings page instead and says what to tap.
- **No Android backup** (`allowBackup="false"`): rides and the session would otherwise go to the rider's Google Drive. Rides come back from the server; the log of a record attempt doesn't, so it must be exported.
- **Review account:** Play demands a login that skips one-time codes. One fixed address (`Links.reviewAccount`) gets a password field; riders still have no passwords.
- **Nothing unfinished in a release:** Nearby riders, group suggestions and notifications have no data behind them until Stage 8, so release builds don't link to them. "Coming later" rows are gone too (amends ADR-017).
- **Adults only (18+)**, because the app shows live positions to other people, and Indian law asks for a parent's verifiable consent below 18.
- **Versions:** Play builds start at 1.0.0 with a build number made from the version (10000 and up), always above the GitHub run numbers.
- **No internet is said, not spun:** a failed load is tried twice more (`retryLoad`) and then shows *Try again*. Before, two layers of retries showed a spinner for minutes.

## ADR-024 Recording rides on the website — Accepted (2026-12-22)
iPhone riders have no app to install (iOS isn't released, ADR-012), and the first of them want to test now. So `track.repsi.app` records rides, with the same recorder, database and upload as the apps.
- **Only while the page is on screen.** Browsers stop GPS when the phone locks or another app or tab is in front; there is no background location for websites, on iPhone or Android. The start screen says so, *Keep screen on* stays on, and coming back starts the location request again. The stretch in between is a straight line. Recording with the screen off needs the native app.
- **Our own small location reader** (`BrowserLocationProvider`, package `web`, already used by the plugins) instead of geolocator's web part. Version 4.2.0 of that passes its time limit in the wrong unit, so the check before a ride could wait for ever, and takes any error for a refusal. Safari also goes on answering "prompt" after Allow, so the app remembers the answer itself. A lost signal doesn't end the recording; a refused permission does.
- **Storage:** Drift on SQLite as WebAssembly. `app/web/sqlite3.wasm` and `app/web/drift_worker.js` come from the releases `sqlite3-3.5.2` and `drift-2.36.0`. **When `drift` or `sqlite3` changes in `pubspec.lock`, replace both files with the ones of that version.**
- **Limits:** the browser may clear its storage (Safari after 7 days without a visit; at once in a private tab), so a ride is only safe once it is uploaded. The page must be loaded while online. Use one tab: two tabs would both record. iPhones report no battery level to websites. Web points count as `phone`.
- **Revisit** when there is an iPhone app (TestFlight).

## ADR-025 Riders name their rides — Accepted (2026-12-22)
Riders didn't want names made up from the clock ("Afternoon ride"); they want to say what the ride was.
- **Asked at the finish.** After the hold-to-finish the ride is already saved; then a sheet asks for a name, with an empty field and an example as hint. *Skip* keeps it unnamed. Lists show an unnamed ride as "Untitled ride" in grey, and the date stays underneath. Rename: pencil on the summary, or hold the ride in the history.
- **Stored with the ride**, offline first: `local_rides.title` (Drift schema 5), sent with every ride upload as `p_ride.title`, kept in `rides.title`. A rename marks the ride for upload again. A ride only the server has is renamed with a direct update (RLS), online only.
- **`sync_ride` stays one function**, but details the rider sets go through `private.apply_ride_details(ride, user, p_ride)`. New details (the bike, ADR-026) replace that small function, not the whole upload. A missing key changes nothing, so older apps can't wipe a name.
- **Record attempts** keep their attempt name until the rider gives the ride its own.

## ADR-026 Bike garage — Accepted (2026-12-22)
Riders have more than one bike and want to see them, and the kilometres on each.
- **Data:** `bikes` (type, brand, model, nickname, photo, default), owner-only RLS for every operation; nobody else ever sees a bike. `rides.bike_id` (set null when a bike goes; a trigger refuses someone else's bike). Types: road, gravel, MTB, hybrid, TT/triathlon, e-bike, fixie/single speed, folding, kids, other; profiles' old single `bike_type` is left as it is.
- **Offline first, like rides:** the garage lives in Drift (`local_bikes`, schema 6) with the phone's UUIDv7, and goes to the server with plain upserts when online (`BikeSync`: changes up, then the server's list down; a bike changed here and not yet up keeps this phone's version). A ride that went up before its bike lost the link; when the bike arrives the phone sends those rides again.
- **Pictures:** each type has a built-in side-view drawing made in code (`BikeArt`, a `CustomPainter`), no orange (ADR-017). Since 2026-12-23 it is worked out from a typical geometry chart for that type (`BikeGeometry`: stack, reach, angles, wheel and tyre size in mm), with shaded tubes, crossed spokes, brakes and a full drivetrain, so the proportions are a real bike's. Paint is white, silver or grey; the gravel bike has tan tyre walls. Our own drawings: no third-party image, no licence to track, nothing to download, sharp at any size. A rider can use their own photo instead (`image_picker`, scaled to 960 px, JPEG 80 %), kept on the phone and in the private bucket `bike-photos` under `{uid}/`.
- **Rides:** the start screen shows the default bike and a picker; *No bike* is allowed. The summary shows the bike and can change it. Km per bike are summed from the ride history in the app (no server view needed).
- **Limits:** 50 bikes per rider. A photo changed on two phones at once: the last upload wins. Photos are not shown on live links or to group members.

## ADR-027 Journeys, popular routes and the cycling router — Accepted (2026-12-22)
Riders want to set out for somewhere far (Coimbatore to Chennai, about 500 km), see what each day takes and be encouraged, ride it with their group, and follow the roads other cyclists use.
- **Router: OSRM with the bike profile on FOSSGIS's public server** (`routing.openstreetmap.de/routed-bike`), **place search: Nominatim**. Both free, no key, OpenStreetMap data (ODbL: "© OpenStreetMap contributors" is shown under the routes). Their policies (checked 2026-12-22): at most 1 request per second, a User-Agent that names the app, no heavy use or scraping; Nominatim also forbids search-as-you-type, wants results cached, and wants apps able to switch service without an update.
- **So the app never calls them itself.** The `route-plan` Edge Function does, for signed-in riders only (10 calls a minute each), one request a second, caches every answer for 30 days (`route_cache`, service role only) and reads the provider addresses from settings. Search runs when the rider submits. GraphHopper (free tier needs a key and allows 500 requests a day) and a self-hosted OSRM/Valhalla were set aside: the first needs an account of the owner's, the second a server. **Revisit** when the public servers limit us: self-host OSRM with the India extract, then change `ROUTING_URL`.
- **Journey progress on the phone:** rides from the start day whose track lies at least half within 3 km of the route count with their full distance, capped at the route's length. Shown: km ridden and to go, km a day from today (remaining ÷ days left including today), days left, ahead/behind an even pace, milestones 10/25/50/75/90/100 % and a line of encouragement that follows from them. Works offline from this phone's rides.
- **Groups:** a journey can belong to a group the owner is in; its members see it and, through `journey_progress`, each member's km (first name and total, nothing about places). Members can't change it.
- **Popular routes:** an own opt-in (`share_popular`, off by default, in Privacy), not discovery: sharing where you ride with everyone, even counted, is a different promise from being matched with nearby riders. `popular_cells` cuts the first and last `max(privacy zone, 300 m)` off each finished route, counts distinct riders per grid cell (about 1/80 of the box) and returns only cells with at least 3. The planner marks the alternative with the largest share on those cells *Most ridden*. White glow on the map, not orange (nothing is live, ADR-017).
- **Costs / limits:** `popular_cells` works on the fly from `rides.route` with a GiST index; fine for thousands of rides, then precompute per cell. With few riders sharing, the layer stays empty, honestly. Ride progress for group members is computed from the server's routes, so a ride still on someone's phone counts once uploaded.
- **Live since 2026-12-25:** the tables of ADR-025 to 028 and 033, and `route-plan`. Before that, bikes and journeys could not leave the phone. `popular_cells` and `journey_progress` used `&&` without its schema, which fails with an empty `search_path`; fixed before they went live (`operator(extensions.&&)`). Write PostGIS operators that way in every function here.

## ADR-028 Garmin: FIT import now, Garmin Connect when Garmin approves — Accepted (2026-12-22, checked again 2026-12-23)
Riders asked for a "Connect Garmin" button like Strava's, with their Garmin data in REPSI live. What Garmin allows (checked 2026-12-22):
- **Garmin Connect's Activity API is not open.** Only companies approved for the **Garmin Connect Developer Program** get keys. After the rider agrees on Garmin's page (OAuth 2.0 with PKCE), Garmin's servers call ours when an activity has **finished and synced** from the watch, with a link to its FIT file. Strava gets exactly this; nothing there is live.
- **Live from the watch needs a Connect IQ app** (Monkey C) installed on the watch that sends positions through the Garmin Connect phone app. A separate project; not in this change.
- **So, now:** *Import a FIT file* (Settings → Garmin). The rider exports the activity from Garmin Connect ("Export original", a .fit inside the zip) or copies it off the watch, and picks it; `file_selector`. Our own reader (`decodeFit`, public FIT protocol: definition/data messages, compressed timestamps, both byte orders, developer fields skipped) takes the `record` points and the session's sport. The ride is then made like a recorded one: Drift first, the rider names it (ADR-025), optional bike, uploaded by `sync_ride` with point source `file`, hidden start/finish as usual. Refused in plain words: not a bike ride, no GPS track, already imported (a ride starting within 2 minutes), damaged file. FIT has no accuracy per point; 5 m is assumed. No package for FIT: the maintained Dart ones are small and we need ~150 lines.
- **Ready, switched off:** the `garmin` Edge Function (app actions `status`/`start`/`disconnect` with the rider's JWT, Garmin's OAuth redirect, and the activity-file webhook), tables `garmin_links` (tokens; no rider role can read them), `garmin_oauth_states`, `garmin_inbox` (rider sees and marks own rows) and the private bucket `garmin-files`. Without `GARMIN_ENABLED=true` it answers `{enabled:false}` and the app shows *Connect Garmin — Coming soon*, never a fake connection. Once on, finished activities land in the inbox and the app imports them through the same FIT path. The webhook can't verify a signature, so it trusts no body: the Garmin user must be linked and the file is fetched from Garmin's API host (`GARMIN_FILE_HOSTS`) with that rider's token.
- **Amends ADR-023:** the Garmin row isn't a "coming later" placeholder: the screen has a working import; only its Connect button says *Coming soon*.
- **What the owner must do to switch Connect on** (needs the owner's accounts; not done):
  1. Apply at developer.garmin.com → *Garmin Connect Developer Program*, **Starter** access (company, website, privacy policy URL, app description, business model, expected users). Ask for the **Activity API** (activity files), not only the Health API. According to press reports (Garmin Rumors, 21 October 2026, citing DC Rainmaker; not confirmed on Garmin's own pages) new applications were closed from March 2026 and reopened in October with two business tiers: Starter, free up to 1,000 users, and Enterprise, paid. The *Personal API key* riders can now make themselves is for a person's own data, not for apps serving others, so REPSI must not ask riders for it.
  2. After approval, in Garmin's developer portal: create the app, get the **client id and secret** (evaluation keys first, production after Garmin's review), set the **redirect URL** to `https://<project>.supabase.co/functions/v1/garmin`, and the **activity-files push/ping URL** to the same address.
  3. Follow Garmin's brand guidelines for the button and the "Garmin Connect" attribution; Garmin reviews this before production keys.
  4. Deploy the function and the migration, then set secrets `GARMIN_CLIENT_ID`, `GARMIN_CLIENT_SECRET`, `GARMIN_ENABLED=true`; check `GARMIN_AUTHORIZE_URL`, `GARMIN_TOKEN_URL`, `GARMIN_USER_ID_URL`, `GARMIN_DEREGISTER_URL` against the documentation Garmin sends (defaults are the documented OAuth 2.0 PKCE endpoints).
  5. Test with one account on the evaluation keys before asking for production.
- **Not done / limits:** the function has not been run or deployed; the migration went live on 2026-12-25. Files in `garmin-files` and `bike-photos` stay in Storage when an account is deleted; the account deletion should clear them (follow-up). Heart rate still comes from the health store (ADR-016), not from FIT.
- **Checked 2026-12-23:** the `garmin` function is **not deployed** (the project answers 404), so *Coming soon* is what riders see, correctly. Fixed: the zip that *Export Original* downloads is now read as it is; a file Garmin sent that we couldn't fetch is answered with 503 instead of 200, so Garmin sends it again rather than the ride being lost; a ride starting within 2 minutes of one already here is refused (the code used 5 seconds, so the same ride from phone and watch came in twice).

## ADR-029 Samsung Health: GPX import and heart rate — Accepted (2026-12-23)
Riders with a Galaxy Watch asked for the same as Garmin riders. What Samsung allows (checked 2026-12-23):
- **Health Connect:** Samsung's list of what Samsung Health shares has exercise sessions, distance, heart rate, power and speed, but **no route**. A ride without a route is no use here, so Health Connect gives heart rate only, which already worked (ADR-016); the texts now name Samsung Health.
- **Samsung Health Data SDK** has the exercise location, but an app may only be distributed with it after Samsung approves a **partnership request**. Android only.
- **GPX:** riders report that Samsung Health exports walks, hikes and bike rides as GPX, without heart rate. Where the menu item is differs between versions, and some report it missing.
- **So, now:** Settings → *Samsung Health*: *Import GPX file*, and the heart-rate permission. The screen says that nothing is automatic or live.
- **One importer:** `features/imports` (`RideImporter`) takes FIT, GPX or a zip with either, for Garmin and Samsung alike. GPX: times without a zone are UTC; a file without times is a planned route and refused; another sport in `<type>` is refused; a new `<trkseg>` is a pause, not ridden distance. A GPX file that doesn't name its sport is taken as a ride.
- **Packages:** `xml` (GPX) and `archive` (zip), both pure Dart, all platforms, maintained, and already in the build through other packages.
- **To get automatic rides** the owner requests a partnership at developer.samsung.com → Health Data SDK (package name and signing SHA-256), then it needs a Kotlin bridge. Not started.
- **Not verified:** a file from a real Samsung phone, and Samsung Health's heart rate on a real phone. The tests use files built by hand.

## ADR-030 Following a route during a ride — Accepted (2026-12-25)
Riders plan a journey but couldn't see it while riding.
- **What it does:** the planned line on the live map, km to go, a finish flag, and a warning when the rider leaves the route, with the distance back to it. Picked on the start screen or with *Ride this route* on a journey.
- **No turn-by-turn.** OSRM can give the steps, but wrong directions on a bike are worse than none, and rerouting needs internet. The line on the map is honest about what we know.
- **Works without internet:** the journey and its line are kept on the phone (`JourneyCache`), and so is the route being followed.
- **The router now sends the road's full shape** (`overview=full`), thinned to 10 m on our server. Before, the line of a long route cut corners by hundreds of metres. Journeys made earlier keep their coarse line, so the allowed distance grows with the line's coarseness; making the journey again gives a precise one. Amends ADR-027.
- **Out and back on one road** was the hard case: the same place belongs to two parts of the route. The follower stays near the furthest point reached and prefers going on to going back. Tests cover turning early and going back for a bottle.

## ADR-031 Spoken updates — Accepted (2026-12-25)
- **`flutter_tts`** (4.2.5, Android, iOS, web, maintained): the phone's own voice, nothing sent anywhere, no cost. Off by default, English only for now.
- **Other sound:** music gets quieter while the phone speaks. A phone without a voice stays silent, and the ride goes on.
- **iOS** needs the `audio` background mode to speak with the screen off. Apple allows it for audible content; the review notes should name the spoken updates.

## ADR-032 SOS, long stop and crash check: the phone asks, people send — Accepted (2026-12-25)
- **The limits:** an iPhone app can't send an SMS by itself (`MFMessageComposeViewController` and `sms:` links always need the user). Android can with `SEND_SMS`, but Google Play keeps that permission for the default SMS app and a few approved uses. So without a paid provider (ADR-010) nothing can go out by itself, and the screens say so.
- **SOS:** hold for 2 seconds; the SMS app opens with every contact, the place and a 24-hour live link. Another button sends the same text through any app; *Call 112* is always there. No WhatsApp-only route: SMS needs the least signal.
- **Long stop:** asks after 20 minutes. It may be a tea stop, so nobody else hears about it.
- **Crash check, a trial, off by default:** `sensors_plus` (7.1.1) for the knock, GPS for "not moving". The limits come from what phones can measure, not from recorded crashes. It will miss crashes and will ask after some potholes with a stop. The switch says "trial", that it can miss a crash and that it tells nobody. **Don't advertise it** before field test 20.
- **Notifications:** `flutter_local_notifications` (23.2.0), made on the phone. It needs core library desugaring on Android (`desugar_jdk_libs`).
- **Contacts are kept on the phone** (removed at sign-out): someone who needs help may have no internet.

## ADR-033 Bike service reminders — Accepted (2026-12-25)
- **Counted from the rides on a bike**, like its km (ADR-026): chain oil 250 km, brake pads 1,000, chain wear 3,000, tyres 4,000, full service 5,000. Common advice, not a maker's schedule; the rider can change or switch off each one. *Done* starts the count again.
- **Stored** in `bikes.service` as JSON and in Drift (schema 7). A new job needs no migration. An app update before the server has the column loses nothing: the reminders stay on the phone and go up later.
- **No notifications:** the garage and the start screen show what is due, which is when a rider can do something about it.

## ADR-034 Offline maps along a route — Accepted (2026-12-25)
- **OpenFreeMap allows it** (terms checked in December 2026) when the user starts it, with at most 3,000 tiles and 50 MB per area, at most 4 at a time, a User-Agent naming the app, and the credit shown. So it is a button on a journey, never automatic. ADR-009's "never prefetch" is about OpenStreetMap's own tiles and still holds for those.
- **Plain files, no package:** a folder per journey with tiles, letters (fonts) and our map style pointing at them with `file://`. `flutter_map` caching packages work on pictures, not on this vector map, and MapLibre's own offline store isn't reachable through `flutter_mapigrade`.
- **Detail:** tiles along the route, from the whole world down to street level. A long route stops at a coarser level when it reaches the limit; the screen says how much is saved. A download that breaks off goes on where it stopped and isn't offered as saved before it is complete.
- **Only where the vector map runs** (Android 10 and newer, iPhone). Not on the website.
- **Still to prove on a phone:** that the map engine draws from `file://` addresses. If it doesn't, the ride shows its line on an empty map, as without a saved map (field test 19).

## ADR-035 Wind and weather from MET Norway — Accepted (2026-12-25)
- **Why MET Norway:** worldwide, free also for commercial use (NLOD 2.0 / CC BY 4.0), no key. Open-Meteo's free service is for non-commercial use; others want an account.
- **Its rules:** credit "Data from MET Norway", a User-Agent naming the app, no more than 4 decimals, wait for `Expires`, and phones go through a server of ours. So the `route-plan` function asks, and caches per place.
- **Privacy:** the phone rounds each place to 0.1° (about 11 km) before it leaves. MET Norway sees our server, not the rider.
- **Shown:** four hours from now; on a route at 18 km/h, the usual touring pace, with the wind against the direction the route goes there. Asked only when the rider taps. Rain has an amount in the near days only; otherwise "Rain unknown".

## ADR-036 "Will I make it?": arrival, daylight and battery worked out on the phone — Accepted (2027-01-01)
- **What it does:** while a route is followed, the app knows the km to go and how this ride has gone so far, breaks included. From that come the arrival time, the km at which the sun sets and the km at which the phone switches off. It warns once per ride for each, out loud and with a banner, or a notification when the app isn't on screen.
- **No internet, no service:** sunset comes from the sunrise equation (a few minutes off at most), the battery from how fast this ride has used it. Nothing is uploaded, unless the rider's live link shows it (ADR-039).
- **Limits:** the pace knows nothing about the hills or wind ahead, and the sheet says it is an estimate. Battery needs 15 minutes and 2 % of use before it says anything. Phones report whole percents and some jump near the end; the warning keeps a margin of 10 % of the remaining time.
- **Pace** = distance ÷ time since Start, but never below 60 % of the moving average, so one long lunch doesn't push the arrival into the night.
- **Without a route** there is nothing to compare with, so only a phone with less than 90 minutes and 30 % left is worth a warning.
- **Phones have limits:** an app can't dim the screen for good or switch on battery saving. Pressing OK on the battery warning lets the screen turn off, which saves the most.

## ADR-037 Road notes: four kinds, no names, released after the ride — Accepted (2027-01-01)
- **Four kinds only:** dogs, broken road, drinking water, puncture shop. No text: nothing to moderate or translate, and it works with a glove on. Police and speed checks are left out on purpose.
- **Told by direction, not by route:** about 300 m ahead, within 45° of the way the rider is heading, so it works on any ride. Told once; after passing, the app asks "still there?".
- **Works without internet:** notes around the rider (20 km) and along a followed or saved route are kept in Drift. New notes and answers wait there until the server has them.
- **Privacy:** the server never says who wrote a note, and gives its age in whole days. Others see a note only after the writer's ride has finished, and never inside that ride's hidden start or finish. Otherwise a fresh note would show that someone is on that road now, or point to a home. The price: a rider one hour behind doesn't get it. The app also refuses to take a note in the start zone.
- **Asking for notes** sends the place rounded to about 1 km; along a route it sends the route. Neither is stored.
- **Going stale:** dogs 60 days, broken road 120, water and puncture shops 365, counted again whenever someone confirms. Two riders in a row saying "gone" remove a note. A rider can write 100 a day.

## ADR-038 Ride certificate: checked by the server, honest about its limits — Accepted (2027-01-01)
- **What it is:** the server works out distance, times and gaps from the points it holds, freezes them, and gives a 12-character code (60 bits). The app shows it as a card with a QR code; `track.repsi.app/c/#CODE` shows the same facts from the server, so an edited picture is caught.
- **What makes it worth something:** the share of points that reached the server within 15 minutes of being recorded. That can't be added afterwards. Gaps, and distance faster than 80 km/h, are shown rather than judged.
- **What it can't do:** prove who rode, or that the phone got real GPS. Someone determined can feed a phone false positions. The app and the page both say so. Don't advertise it as proof for records; the evidence for those stays with ADR-022.
- **Refused** for rides from a file, rides under 1 km, and rides not completely uploaded.
- **Distance** is the smaller of the sum of the points and the app's own figure; GPS wander only ever makes the sum too long.
- **Places** are shown only if the rider asks for the route, and then without at least 300 m at each end. Withdrawing it, or deleting the ride, ends it at once.
- **Package `qr`** (3.0.2, Dart team member's package, pure Dart): makes the code; we draw it ourselves. 4.x exists and wasn't needed.

## ADR-039 Live page for family: arrival, battery, "reached safely" — Accepted (2027-01-01)
- **What people at home ask** is when the rider arrives and whether silence means trouble. So the live page can show the arrival time and the phone's battery. A low battery explains a page that stops.
- **Where the rider is going is never sent,** only the time. The rider can switch both off per link; links from older apps don't have them.
- **"Say I reached safely"** is a switch at the finish, off each time. It keeps an "until the ride ends" link alive for 12 hours with that one sentence and no place. Before, it was gone after 10 minutes, and whoever looked in the morning found a dead link. It is never set by itself: finishing a ride isn't the same as being safe.
- Battery and arrival live on the ride's row while it goes on and are cleared when it ends.

## ADR-040 Group signals come back with the ride's own uploads — Accepted (2027-01-01)
- **What it does:** one tap sends "puncture", "wait for me", "taking a break" or "all good" to the group; the others hear it.
- **Why not Realtime:** the group channel closes when the app goes to the background (ADR-021), and that is where the phone is during a ride. Uploads go on with the screen off. So `sync_ride` answers with the signals of the last 10 minutes, and the phone says each one once.
- **How fast:** as often as the phone uploads, about 4 seconds while the group is riding and up to 20 while standing still. A rider without internet hears it when they are back within 10 minutes, with its age.
- **Push messages** would reach riders who aren't recording too, but need Firebase and an account; not now.
- **Not sent later by itself:** without internet the app says that nobody heard it. "Wait for me" an hour late does harm.
- Blocked riders don't hear each other. Six signals a minute.
