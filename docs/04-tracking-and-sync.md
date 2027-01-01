# 04 — GPS tracking, offline storage and sync

## Ride state machine

```mermaid
stateDiagram-v2
  [*] --> preflight
  preflight --> recording: checks pass / "start anyway"
  preflight --> [*]: cancelled
  recording --> paused: user pause
  paused --> recording: user resume
  recording --> finished: finish
  paused --> finished: finish
  recording --> discarded: discard (confirm)
  paused --> discarded
  finished --> [*]
  discarded --> [*]
```

State is persisted in Drift (`local_rides.status`) on every transition, so a killed app can rebuild it.

## Platform background setup

### Android
- Foreground service, `android:foregroundServiceType="location"`, permissions `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `ACCESS_FINE_LOCATION`, `POST_NOTIFICATIONS` (13+).
- Service must be started while the app is in the foreground (Android 12+ restriction) — i.e. from the Start button.
- Ongoing notification. **V1 (geolocator):** static "Ride in progress — REPSI TRACK is recording your route. Tap to open." with a monochrome bike icon (`drawable/ic_stat_ride`); geolocator can't update the text or add Pause / Finish actions. Live km/time and action buttons need ADR-003 option 3 (own Kotlin service).
- Back on the app's last screen sends it to the background, like Home (`MainActivity`). Closing the activity would destroy the Flutter engine and, with it, geolocator's stream, so the ride would stop: Android 8–11 always closes on Back, and an Android 16 emulator did too (2026-12-18). With the fix, the same emulator kept the service running and recorded 26 more points after Back.
- Swiping the app away from Recents mid-ride does not stop recording. Android destroys the activity, and by default the Flutter engine goes with it, along with geolocator's stream and service (seen on the emulator: recording ended silently until the app was reopened). `RideFlutterFragment` keeps the engine in the process while the ride service is in the foreground, and the next `MainActivity` takes it over, so reopening shows the same ride. The same path covers Android closing the activity to free memory. With no ride recording, or a paused one, the engine is destroyed as usual. Verified on an Android 16 emulator (2026-12-18) by removing the app's task (the test image has no Recents screen). Some phone makers force-stop swiped apps, which no app can prevent; recovery on launch covers those (field test 5, still to run on real phones).
- The "Keep screen on" switch only keeps the live ride screen lit while recording (`screen_wake.dart`, ADR-018). Recording doesn't depend on it.
- `WAKE_LOCK` is held by geolocator's service while recording (since ADR-022). Do request battery-optimisation exemption with an explanation (OEM guide, FR-5).
- Restart after process death: `START_STICKY` + on next app launch, recovery logic (below). After reboot, do **not** auto-start (Android forbids starting location FGS from `BOOT_COMPLETED` on 14+); show a notification "Ride paused by phone restart — tap to resume".

### iOS
- `UIBackgroundModes: location`; `NSLocationWhenInUseUsageDescription`.
- `CLLocationManager`: `allowsBackgroundLocationUpdates = true`, `showsBackgroundLocationIndicator = true`, `pausesLocationUpdatesAutomatically = false`, `activityType = .fitness`, `desiredAccuracy = kCLLocationAccuracyBest`.
- If the app is terminated by the user, iOS stops updates; on relaunch, recovery offers to resume.
- `UIBackgroundModes: audio` is there for spoken updates only (ADR-031): without it iOS cuts the voice when the screen is off. It isn't used to keep the app alive. Not yet tried on an iPhone.

### Website (ADR-024)
- `BrowserLocationProvider` uses the browser's location API. It records only while the page is on screen: a browser stops GPS when the phone locks or another app is in front, and a website can't change that. The start screen says so.
- Back on screen, the recorder asks for location again (`RideRecorder.onForeground`), without a new segment. Reloading the page recovers the ride like an app restart.
- Drift runs on SQLite in WebAssembly and stores in the browser.

Default implementation: `geolocator` with `AndroidSettings(foregroundNotificationConfig: …)` and `AppleSettings(allowBackgroundLocationUpdates: true, activityType: fitness, showBackgroundLocationIndicator: true)`. See ADR-003 for the fallback if device tests show gaps.

Implemented in Stage 4: `GeolocatorLocationProvider` (features/tracking/data), `RideRecorder` (features/tracking/application), `LocalRideStore` (Drift). The location service starts with the stream (Start / Resume button) and stops when the stream is cancelled (Pause / Finish / Discard) — always from the foreground. If the stream fails mid-ride (permission revoked, location switched off), the ride auto-pauses so the gap isn't counted, and the live screen shows the reason with a Resume button (field test 6). Resume first re-checks location: a removed permission is requested again, and when Android no longer shows the prompt, Settings opens; recording only restarts once access is back (verified on a Galaxy S25, Android 17, 2026-12-18).

Notification permission (Android 13+): without it the "Ride in progress" notification is hidden, although recording continues. Onboarding asks for it, but riders who onboarded on the web never see that screen on the phone, so the pre-ride check shows a "Ride notification" row and Start asks once while Android still allows the prompt. Recording never waits on the answer.

## Adaptive cadence

> **Deferred to Stage 10 (battery tuning).** With geolocator, changing interval or distance filter means cancelling and re-listening to the stream, which stops and restarts the Android foreground service — and Android 12+ forbids starting it while the app is in the background (screen off). A profile switch mid-ride would silently end tracking. Stage 4 therefore keeps one subscription per riding period at the `moving` profile (2 s, no distance filter: a phone that reports nothing while standing still can't be told from one that lost its signal). Adaptive cadence returns only together with a service that can change its request without restarting (ADR-003 option 3).

| Profile | Android interval | distanceFilter | When |
|---|---|---|---|
| moving | 2 s | 0 | speed > 1.5 m/s in last 10 s |
| slow | 5 s | 5 m | 0.5–1.5 m/s |
| stationary | 15 s | 0 | < 0.5 m/s for 30 s |
| paused | provider stopped, low-power 30 s probe only for auto-resume (V1.1) | | |

Switching profile re-subscribes the stream. Values are config constants, tuned in field tests.

## Point filter (runs before Drift write)

A sample is **rejected** if any of:
1. `accuracy > 25 m` (keep the sample only to update the GPS-quality indicator).
2. Timestamp older than the last accepted point, or duplicate timestamp.
3. Implied speed from last accepted point > 25 m/s (90 km/h) — teleport/jump.
4. Mock location flag set and build is not dev flavor.
5. Not far enough from the last accepted point (`standing`): 5 m, or more when the fix is less accurate (`movementStepM`: 1 × accuracy while moving or when the speed is unknown, 2.5 × when the phone reports under 0.7 m/s). Standing still, a position wanders by about its accuracy. It isn't stored, but it proves there is a signal: 10 s of such samples means the rider stands still, 10 s of silence means the signal is lost.

6. In the first 10 s after GPS (re)starts, a fix more than 5 s older than the start: phones first hand out the last position they knew, from another place. Only those 10 s, so a phone with a wrong clock still records.

A rejected jump, mock or old fix never moves the rider's position for the group or the log; an inaccurate one only up to 100 m, or when there is nothing better.

With only *approximate* location allowed nothing can be recorded. Start asks for precise location again, and the pre-ride check says so.

Accepted samples are lightly smoothed for **display** (exponential smoothing α≈0.3 on speed). Raw accepted values are what we store. The first fix after a resume skips the jump check (the rider may have moved while paused) and its gap is not counted as distance.

### Metrics
- Distance: sum of haversine between consecutive accepted points, skipping segments while paused and segments where both points have accuracy > 15 m and the segment < accuracy. Such a segment isn't lost: the next one is measured from the same point. (Until 2026-12-23 it was dropped, and a ride under trees at ±20 m counted 62 m of 3,000 m.) In simulation (`gps_accuracy_test.dart`) a ride at 3–6 m/s now measures within 6 % up to ±12 m and within 10 % at ±20 m, and ten minutes standing still add under 120 m.
- Moving time: time where segment speed > 0.8 m/s. Distance across a gap without fixes (over 30 s, mostly standing) counts as ridden at the ride's average speed so far, so the average can't exceed the top speed. The **auto-pause** switch (Settings → Riding, on by default) decides which clock the live screen shows: moving time, or time since the start without pauses. Recording itself never stops, so nothing is lost if it guesses wrong, and average speed always uses moving time.
- Max speed: max of 3-point rolling median of `speed_mps` (rejects single spikes).
- Elevation gain/loss: barometer altitude if available, else GPS altitude smoothed over 30 s window with 3 m hysteresis. (Stage 4: GPS altitude only; barometer later.) A change faster than 25 m + 5 m/s is the GPS correcting itself, not a climb: counting starts again from the new height, and the elevation chart moves the earlier part to meet it.
- Calories: MET-based. `kcal = MET(avg_speed) × weight_kg × moving_hours`; MET 4 (<16 km/h), 6 (16–19), 8 (19–22), 10 (22–25), 12 (>25). Hidden if no weight set.

### Route line

What maps draw is derived from the stored points and never changes them or the distance (`buildRouteLine`, features/tracking/domain/route_builder.dart):

1. Break the line where recording stopped or the signal was lost. A break with movement is drawn as a faint dotted jump, so the line never claims a road that wasn't recorded.
2. Drop lone spikes and the scribble of standing still.
3. Smooth with a Kalman filter and a backward pass. Each point counts by its own accuracy: good fixes keep corners sharp, poor ones don't make the line wander.
4. Remove points that change nothing visible.

The public live page runs the same steps in JavaScript (`app/web/live/route.js`); `app/test/fixtures/route_line.json` keeps the two in step.

## Record attempts

Rides of many days that end up as evidence (ADR-022). Same engine, with these differences:

- **Location switched off:** the ride isn't paused and the location stream isn't cancelled, because Android won't let the app start it again from the background. With Google Play services the request should outlive this (read from geolocator's code, **not yet tried on a real phone**). Without them geolocator drops its request; the app starts a new one the next time it is on screen. The second case was tried on an emulator.
- **Standing still:** one point a minute, so a night's rest can be told from a lost signal. These points add no distance.
- **After a restart:** the gap counts as a straight line, and the export lists it.
- **Long rides:** the map line is worked out in pieces of 2,000 points (`GrowingRouteLine`); finished pieces are kept and drawn slightly coarser (5 m). The pending count uses the upload index. Finished rides are worked out once, not after every upload. Tested with 300,000 points: recovery took 3.4 s on a PC.

For all rides, the Android service now holds a wake lock (`enableWakeLock`), so fixes are stored while the phone dozes, and the pre-ride check warns when battery saving may stop the recording. Neither can stop a phone maker's own app killer, and after a reboot the rider has to open the app.

## During a ride: route, voice, long stop, crash check

These read the recorder's state (`RideRecorder`) and never write to it, so a fault in one of them can't stop a recording. `app.dart` keeps them alive, so they also work on other screens and with the screen off.

- **Route (ADR-030):** `RouteFollower` finds the rider on the planned line. Allowed distance from the line: 15 % of the line's average segment, between 60 m and 1,500 m (old journeys have a coarse line), plus the GPS accuracy up to 50 m. *Off the route* after 15 s outside it; *arrived* within 60 m of the end. On roads the route uses twice, the search stays near the furthest point reached, and going back costs more than going on. The followed route is kept in the phone's settings, so it survives a killed app.
- **Voice (ADR-031):** speaks once per mark, never while paused.
- **Long stop and crash check (ADR-032):** looked at every 5 s while recording. A crash is a knock of 60 m/s² or more within 8 s of riding at 14 km/h or faster, then 30 s without moving (the first 8 s don't count). Asks for 30 s, then asks for help out loud every 15 s for 5 minutes, or until the rider answers or moves on. A notification goes with it for when the screen is off.
- **Forecast (ADR-036):** looked at every minute and whenever the battery changes. Each warning comes once per ride.
- **Road notes (ADR-037):** `NoteSpotter` looks at each fix. The direction of travel comes from steps of at least 25 m. Notes within 300 m and 45° ahead are told once; 120 m after passing one (within 60 m) the app asks if it is still there. More than 1 km away it is forgotten, so it is told again on the way back. Fetched around the rider every 8 km and whenever the internet comes back, and along the route when one is followed or its map is saved.
- **Warnings** of these two and of group signals go through `RideWarner`: spoken if the rider wants that, a buzz when the app is on screen, a notification when it isn't.

## Local storage (Drift)

```
local_rides(id PK, status, started_at, ended_at, summary json, synced_status: pending|synced, updated_at)
local_points(id PK UUIDv7, ride_id, recorded_at, lat, lng, accuracy, altitude, speed, heading, source,
             upload_state: pending|inflight|acked, attempt_count)
  index (upload_state, recorded_at)
outbox(id PK, kind: ride_upsert|ride_finish|share_create|..., payload json, attempts, next_attempt_at)
```

Write discipline: one transaction per accepted point (or 1-second micro-batch), WAL mode on. Never delete `local_points` until `acked`; delete acked points of rides finished and synced > 7 days ago.

`local_shares` (schema v3) holds the rider's live link: its secret, what it shows, which ride it follows, and whether the server knows its latest state. The secret stays on the phone.

`local_rides.attempt` and `local_log_entries` (schema v4) belong to record attempts (ADR-022); the log is not uploaded.

`local_bikes.service_json` (schema v7) holds the service reminders the rider changed (ADR-033). Emergency contacts and journeys are kept in the phone's settings for use without internet, and removed at sign-out. Saved maps are plain files in the app's own folder.

`local_road_notes` (schema v8) holds the rider's own road notes and those of others nearby or along a route. `change` is what the server hasn't been told yet (add, remove, still, gone); a row keeps it until the server has confirmed. `local_rides.reached_safely` and `local_shares.show_arrival` came with the same version (ADR-039).

`local_rides.pauses_json` (schema v2) stores pauses as `[[startMs, endMs|null], …]` so elapsed time and paused gaps survive a killed app. `summary_json` uses the `public.rides` column names. Discarding a ride sets `status = discarded` and keeps its points; the sync worker (Stage 5) reports the discard and only then may they be purged.

## Sync worker

Implemented in Stage 5: `SyncWorker` + `SyncController` (features/sync/application), `SyncQueue` (features/sync/data), server function `public.sync_ride` (ADR-014).

```mermaid
sequenceDiagram
  participant T as Tracking (Drift)
  participant S as SyncWorker
  participant N as NetworkMonitor
  participant P as Postgres sync_ride()
  N-->>S: online
  loop until nothing pending
    S->>T: oldest ride with changes/pending points; take ≤500 points (oldest first), mark inflight
    S->>P: rpc sync_ride(p_ride, p_points) with the rider's JWT
    P->>P: upsert ride; insert points on conflict (id) do nothing
    P-->>S: {acked[], rejected[]}
    S->>T: mark acked (rejected ones too); ride row synced unless it changed meanwhile
  end
  Note over S: on error → batch back to pending, attempt_count++, backoff 2^n s (max 5 min) + up to 20 % jitter
```

- Triggers: first network reading and every offline → online change, every 30 s (cheap no-op when nothing is pending), every 4 s while someone can see the ride (below), app resume, sign-in, ride finish/discard. One pass at a time; a non-forced trigger respects the backoff.
- Every call carries the ride row, so the ride exists on the server before its points. A ride whose state changed while its request was in flight (pause, finish) is sent again.
- Idempotency comes from client IDs: a retry after a lost response re-inserts nothing and is acked again.
- Points the server can never store (coordinates out of range, timestamp > 5 min in the future) come back as `rejected` and leave the queue; points the server doesn't account for at all stop the pass and back off.
- `inflight` points older than 2 minutes revert to `pending` (crash mid-request).
- Per user: `local_rides.user_id` records who rode. Only the signed-in rider's rides upload, show in history and count as pending; rides without an owner (dev builds before scoping) are claimed by the next signed-in rider. Sign-out is blocked during a ride and the dialog says how many points are still waiting.
- Discarded rides: the worker sends only the ride row with status `discarded`; the server deletes that ride's points, and the phone then deletes its own copy (the server's acknowledgment is the ack for every point of the ride).
- Finished rides keep their local points (history and the summary map read them); purging old acked points waits until history can rely on the server route alone.
- Data use: no gzip yet (PostgREST doesn't decode request bodies); 500 points ≈ 75 KB JSON per batch, about 270 KB per hour of riding.
- `lastSyncAt` lives in memory for the app session (Connection screen, live ride status).

## Live updates

There is no separate publisher and no second stream. The points other people see are the ride's own points, uploaded by the sync worker.

**Live links (Stage 6, ADR-019).** While a link is on and a ride is recording, `ShareController` asks the sync worker to upload every 4 s instead of every 30 s; the points that people see are the ride's own points. Offline, they queue like any others, and the viewer's line fills in after reconnecting. When nothing new was recorded for 20 s (a red light), the worker still sends the ride row, so viewers can tell "standing still" from "no signal". Measured on an emulator: a point shows on the live page within about 10 s.

**Groups (Stage 7, ADR-021).** After each upload the server puts the ride's newest point on the maps of the rider's groups, and its answer says how often to come back (`followed`):

| `followed` | Meaning | The worker then uploads |
|---|---|---|
| `null` | no other member in any of the rider's groups | every 30 s, and only when something is pending |
| `false` | there are others, but nobody rides or looks at the map | every 30 s, even with nothing new (paused, standing still) |
| `true` | another member was riding in the last 2 min, or had the map open in the last 75 s | every 4 s; with nothing new, a sign of life after 20 s |

- So silence always means "no signal", never "standing still", and others may call a rider offline after 60 s.
- A pass while people watch makes one request; points recorded meanwhile wait for the next one. Two requests every 4 s would reach the server's limit of 30 a minute. A pause or the end of the ride doesn't wait.
- Pausing and resuming upload at once while the ride is shared or in a group.
- Offline, points queue like any others. After reconnecting, others see the newest place with the first upload.
- The hidden start zone is applied on the server: within `privacy_zone_m` of the ride's first point no place is stored or sent. When the ride ends, the place is deleted at once.

Discovery (Stage 8) will read the same `live_positions`; today a rider has a row there only while in a group.

## Network monitor

Combines `connectivity_plus` (interface: wifi/cellular/none) with a reachability probe (HEAD to Supabase `/auth/v1/health` every 15 s while riding, or `internet_connection_checker_plus`). States: `online`, `offline`, `captive/limited` (interface up, probe fails). Exposes `lastSuccessfulSyncAt` and `pendingPointCount` from Drift.

Stage 5: `networkStatusProvider` re-probes with `internet_connection_checker_plus` on every interface change and every 15 s while a ride is recording; `NetworkStatus.limited` is the captive/no-internet state ("No internet" on the Connection screen). Last upload, pending count, upload state and an "Upload now" button are on the Connection screen.

## Recovery on launch

Implemented in Stage 4 (`RideRecorder.restore`, triggered when Home first builds):

1. Query Drift for `local_rides.status in (recording, paused)`.
2. If found: rebuild metrics from `local_points`, show "Ride recovered" banner, restart provider + FGS if status was `recording` (Android requires foreground, which we are at launch).
3. If last point is > 6 h old: ask "Finish this ride?" instead of resuming. (The ride is restored as paused and its end time is its last fix.)
4. After a phone restart the ride is recovered the next time the app opens; the "Ride paused by phone restart" notification is not built yet.
