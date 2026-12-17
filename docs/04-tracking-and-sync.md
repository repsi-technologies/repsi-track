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
- Ongoing notification: "Ride in progress · 12.4 km · 00:41" with Pause / Finish actions.
- `WAKE_LOCK` not needed; the FGS + location request keeps updates flowing. Do request battery-optimisation exemption with an explanation (OEM guide, FR-5).
- Restart after process death: `START_STICKY` + on next app launch, recovery logic (below). After reboot, do **not** auto-start (Android forbids starting location FGS from `BOOT_COMPLETED` on 14+); show a notification "Ride paused by phone restart — tap to resume".

### iOS
- `UIBackgroundModes: location`; `NSLocationWhenInUseUsageDescription`.
- `CLLocationManager`: `allowsBackgroundLocationUpdates = true`, `showsBackgroundLocationIndicator = true`, `pausesLocationUpdatesAutomatically = false`, `activityType = .fitness`, `desiredAccuracy = kCLLocationAccuracyBest`.
- If the app is terminated by the user, iOS stops updates; on relaunch, recovery offers to resume.

Default implementation: `geolocator` with `AndroidSettings(foregroundNotificationConfig: …)` and `AppleSettings(allowBackgroundLocationUpdates: true, activityType: fitness, showBackgroundLocationIndicator: true)`. See ADR-003 for the fallback if device tests show gaps.

## Adaptive cadence

| Profile | Android interval | distanceFilter | When |
|---|---|---|---|
| moving | 2 s | 5 m | speed > 1.5 m/s in last 10 s |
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

Accepted samples are lightly smoothed for **display** (exponential smoothing α≈0.3 on speed). Raw accepted values are what we store.

### Metrics
- Distance: sum of haversine between consecutive accepted points, skipping segments while paused and segments where both points have accuracy > 15 m and the segment < accuracy (jitter while stationary).
- Moving time: time where segment speed > 0.8 m/s.
- Max speed: max of 3-point rolling median of `speed_mps` (rejects single spikes).
- Elevation gain/loss: barometer altitude if available, else GPS altitude smoothed over 30 s window with 3 m hysteresis.
- Calories: MET-based. `kcal = MET(avg_speed) × weight_kg × moving_hours`; MET 4 (<16 km/h), 6 (16–19), 8 (19–22), 10 (22–25), 12 (>25). Hidden if no weight set.

## Local storage (Drift)

```
local_rides(id PK, status, started_at, ended_at, summary json, synced_status: pending|synced, updated_at)
local_points(id PK UUIDv7, ride_id, recorded_at, lat, lng, accuracy, altitude, speed, heading, source,
             upload_state: pending|inflight|acked, attempt_count)
  index (upload_state, recorded_at)
outbox(id PK, kind: ride_upsert|ride_finish|share_create|..., payload json, attempts, next_attempt_at)
```

Write discipline: one transaction per accepted point (or 1-second micro-batch), WAL mode on. Never delete `local_points` until `acked`; delete acked points of rides finished and synced > 7 days ago.

## Sync worker

```mermaid
sequenceDiagram
  participant T as Tracking (Drift)
  participant S as SyncWorker
  participant N as NetworkMonitor
  participant E as Edge fn sync-points
  participant P as Postgres
  N-->>S: online
  loop until no pending
    S->>T: take ≤500 pending (oldest first), mark inflight
    S->>E: POST {ride, points[]} (gzip)
    E->>P: insert ... on conflict (id) do nothing
    E-->>S: 200 {acked_ids}
    S->>T: mark acked
  end
  Note over S: on error → mark pending, attempt++, backoff 2^n s (max 5 min) + jitter
```

- Triggers: network becomes reachable, every 30 s while online during a ride, app resume, ride finish.
- Ride row is upserted before its points (outbox ordering by kind priority).
- Idempotency comes from client IDs: a retry after a lost response just re-inserts nothing.
- `inflight` rows older than 2 minutes revert to `pending` (crash mid-request).
- Data use: 500 points × ~60 B gzip ≈ 30 KB per batch.

## Live publisher

- Active when: rider is in a group, has an active share link, or discovery is on — and online.
- Every 5 s (moving) / 30 s (stationary): POST newest accepted point to `live-update`. No queue: if offline, drop; on reconnect send newest only.
- Server updates `live_positions`, appends to `recent_track` (trim to 3 min), broadcasts to `group:{id}` and `share:{id}` channels, applying the privacy zone (suppress while within `privacy_zone_m` of ride start; at finish, the last segment is trimmed in stored share route).

## Network monitor

Combines `connectivity_plus` (interface: wifi/cellular/none) with a reachability probe (HEAD to Supabase `/auth/v1/health` every 15 s while riding, or `internet_connection_checker_plus`). States: `online`, `offline`, `captive/limited` (interface up, probe fails). Exposes `lastSuccessfulSyncAt` and `pendingPointCount` from Drift.

## Recovery on launch

1. Query Drift for `local_rides.status in (recording, paused)`.
2. If found: rebuild metrics from `local_points`, show "Ride recovered" banner, restart provider + FGS if status was `recording` (Android requires foreground, which we are at launch).
3. If last point is > 6 h old: ask "Finish this ride?" instead of resuming.
