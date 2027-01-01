# 06 — API contracts

All Edge Functions require a user JWT (`Authorization: Bearer`) unless marked **public**. Request/response bodies are JSON (sync-points accepts `Content-Encoding: gzip`). Errors: `{ "error": { "code": "string", "message": "string" } }` with 4xx/5xx.

Direct PostgREST (RLS-protected) is used for: own profile, emergency contacts, devices, own rides/history, own shares list, unblocking (`blocks` delete).

## sync_ride — `POST /rest/v1/rpc/sync_ride`

**SQL function (security definer, ADR-014), not an Edge Function** — called with `supabase.rpc('sync_ride', params: {p_ride, p_points})` and the rider's JWT. Migration: `supabase/migrations/20261218045402_sync_ride.sql`. Smoke test: `supabase/tests/sync_smoke.sql`.

```json
{
  "p_ride": { "id": "uuidv7", "status": "recording", "started_at": "…Z", "ended_at": null,
              "summary": { "distance_m": 0, "moving_time_s": 0, "…": "…" }, "discovery_enabled": false,
              "title": "Sunday hills" },
  "p_points": [
    { "id": "uuidv7", "t": "2026-12-17T06:01:02.123Z", "lat": 12.97, "lng": 77.59,
      "acc": 6.5, "alt": 912.3, "spd": 6.1, "hdg": 84.0, "src": "phone" }
  ]
}
```
Rules: ≤ 1000 points (else `too_many_points`, 22023); `ride.id` must belong to the caller or not exist (else `forbidden`, 42501); a finished ride never goes back to recording/paused; a new active ride closes any other active ride of the caller at its last point (one active ride per user).
Points: stored with `on conflict (id) do nothing`; out-of-range lat/lng, negative accuracy or `t` > 5 min in the future → `rejected` (never retried). Negative speed is stored as null.
Status `discarded`: the server deletes the ride's points and clears its route; later uploads for that ride are acked and ignored.
Status `finished`: `rides.route`, `start_point`, `end_point` are rebuilt from the stored points.
Response `{ "acked": ["uuid", …], "rejected": ["uuid", …] }` — `acked` includes IDs that already existed (idempotent).
Since 2026-12-19 the answer also holds `followed`: `null` (no other member in the rider's groups), `false` (others, but nobody rides or looks) or `true` (upload every 4 s); docs/04 → Live updates. Missing for a discarded ride and from older servers; treat as `null`.
Side effect: the ride's newest point goes to `live_positions` and to the rider's group channels (ADR-021). A failure there never fails the upload.
Rate limit: 30 calls/min/user (`rate_limited`, 53400).
Ride details (since 2026-12-22, ADR-025): `title` (the rider's name for the ride, trimmed, at most 80 characters; blank or `null` removes it) is applied by `private.apply_ride_details`. A key that is missing leaves the stored value alone, so older apps never wipe a name. Migration `20261225072223_ride_titles.sql`. `bike_id` (ADR-026, `20261225072525_bike_garage.sql`): one of the caller's bikes, or `null` for none; a bike the server doesn't have yet is skipped, and the phone sends the ride again once the bike is up.
Since 2027-01-01 (ADR-039, ADR-040): during a ride `p_ride.phone` may hold `{ "battery": 0–100 | null, "charging": bool, "eta": "…Z" | null }`, sent only while a live link shows it; `p_ride.reached_safely: true` comes with the finish. The answer holds `signals`: `[{ "id", "signal": "puncture | wait | break | go", "name", "ago_s" }]`, the group's signals of the last 10 minutes, the same ones again with every answer. Missing from older servers.

## my_ride_history — `POST /rest/v1/rpc/my_ride_history`

SQL function, security invoker (rides RLS applies). `{ "p_limit": 100 }` (1–500) → the caller's finished rides, newest first: `id, title, bike_id, started_at, ended_at, distance_m, moving_time_s, elapsed_time_s, avg_speed_mps, max_speed_mps, elevation_gain_m, elevation_loss_m, calories_kcal, route_geojson` (LineString simplified to ~3 m, 6 decimals). The app merges these with rides on the phone (the phone's copy wins). A ride only the server has is renamed with `update rides set title = … where id = …` (RLS `rides_all_self`).

## Bikes — table `bikes` and bucket `bike-photos`

No function: the app reads and writes `bikes` through PostgREST with the rider's JWT; RLS (`bikes_all_self`) limits every operation to the rider's own rows. Upserts use the phone's UUIDv7. One default per rider (unique index): the app clears the old default before setting a new one. Photos: `storage.from('bike-photos').uploadBinary('{uid}/{bike}.jpg', …)`, private, 2 MB, JPEG/PNG/WebP, own folder only. `ride.bike_id` can also be set with a plain update of the rider's ride. `service` (ADR-033) is JSON per job: `{ "lube": { "every_km": 250, "on": true, "done_at": "…Z" }, … }`. On a server without that column the app leaves it out and keeps the reminders on the phone.

## route-plan — Edge Function (ADR-027)

`POST /functions/v1/route-plan` with the rider's JWT (`verify_jwt: true`). Checks `route_quota()` first (10/min/rider), then answers from `route_cache` (30 days) or asks the provider, at most once a second per instance, with a User-Agent naming REPSI.
- `{ "action": "search", "q": "Coimbatore" }` → `{ "places": [{ "label", "lat", "lng" }] }` (≤ 5). Sent when the rider submits, never per keystroke.
- `{ "action": "route", "from": {lat, lng}, "to": {lat, lng} }` → `{ "routes": [{ "distance_m", "duration_s", "coordinates": [[lng, lat], …] }] }`, up to 3 alternatives. The line is the road's full shape, thinned so that it stays within 10 m of the road (more on very long routes) with at most 8,000 points (ADR-030).
- `{ "action": "weather", "points": [{lat, lng}, …] }` (≤ 5) → `{ "points": [{ "lat", "lng", "hours": [{ "at", "temp_c", "wind_mps", "wind_from_deg", "rain_mm", "symbol" }] }] }`. `rain_mm` and `symbol` can be null. The app rounds places to 0.1° (about 11 km) before sending. Cached per place until the time MET Norway gives (`Expires`) (ADR-035).
- Errors `{ "error": { "code" } }`: `rate_limited` (429), `not_found` (404), `too_far` (> 2 500 km, 400), `disabled` (503), `bad_request`, `upstream` (502), `not_authenticated` (401).
- Settings (function secrets): `ROUTING_URL` (default `https://routing.openstreetmap.de/routed-bike/route/v1/driving`, FOSSGIS OSRM bike profile), `GEOCODE_URL` (default Nominatim), `WEATHER_URL` (default MET Norway Locationforecast 2.0 compact), `ROUTE_PLAN_ENABLED`. Changing them switches provider without an app release.

## garmin — Edge Function (ADR-028), off until Garmin approves REPSI

`verify_jwt: false`; one address for three callers.
- App, with the rider's JWT (checked by the function): `{ "action": "status" }` → `{ "enabled", "connected", "connected_at" }` (`enabled: false` while `GARMIN_ENABLED` isn't `true`: the app shows *Coming soon*); `{ "action": "start" }` → `{ "url" }` Garmin's consent page (PKCE, state kept 15 min); `{ "action": "disconnect" }` → `{ "connected": false }`.
- Garmin's OAuth redirect: `GET ?code&state` → a short page "Garmin is connected, go back to the app".
- Garmin's activity-files ping: `POST { "activityFiles": [{ userId, summaryId, fileType, callbackURL, startTimeInSeconds, activityName }] }` → 200, or 503 `retry` when a file couldn't be fetched or stored, so Garmin sends it again. FIT only, from `GARMIN_FILE_HOSTS`, fetched with the linked rider's token, stored as `garmin-files/{uid}/{summary}.fit` with a `garmin_inbox` row.
- The app lists `garmin_inbox` (status `pending`), downloads the file, imports it like a picked FIT file and sets `status` to `imported` (or `skipped`).
- Errors `{ "error": { "code" } }`: `unauthorized` (401), `disabled` (503), `bad_request` (400), `upstream`.
- Imported points reach `sync_ride` with `src: "file"`.

## popular_cells — `POST /rest/v1/rpc/popular_cells`

`{ p_south, p_west, p_north, p_east }` (box ≤ 6°) → `{ "cell_deg": 0.005, "cells": [{ "lat", "lng", "riders" }] }`; `lat/lng` is a cell's centre, `riders` ≥ 3. Errors `invalid_box`, `box_too_big` (22023), `rate_limited` (53400). The app scores the router's alternatives by the share of their length in these cells and marks the best one *Most ridden*.

## Journeys — table `journeys`, `journey_progress`

Plain PostgREST on `journeys` (select with `cycling_groups(name)`; upsert with the phone's UUIDv7; end = `status: 'ended'`). `journey_progress({ p_journey_id })` → rows `{ user_id, name, ridden_m, is_me }` for the owner and the group's current members: finished rides since `starts_on` whose route lies at least half within 3 km of the journey. The app shows the rider's own progress from the phone's rides (works offline) and the group's from this function.

## group_live — `POST /rest/v1/rpc/group_live`

SQL function (security definer, ADR-021). `{ "p_group_id": "uuid" }` → `null` for anyone who isn't a current member of an active group, otherwise:

```json
{ "now": "…Z", "topic": "group:{id}:{epoch}",
  "members": [
    { "user_id": "uuid", "name": "Asha", "role": "leader", "status": "active", "hidden": false,
      "seen": "…Z", "t": "…Z", "lat": 12.98, "lng": 77.59, "spd": 5.5, "hdg": 0, "acc": 5, "dist": 1112 }
  ] }
```
`status`: `active`, `paused`, `finished`, `idle` (no ride running). "Offline" is worked out by the app from `seen` and `now`. `lat` to `acc` are missing when the place is hidden, unknown or over 2 hours old. `topic` is the Realtime channel to listen on until the next answer. A call also tells the group's riders that someone is looking. Rate limit: 60 calls/min/user.

The planned `live-update` Edge Function was dropped: `sync_ride` does its job.

## groups

**Implemented as SQL RPCs (security definer), not an Edge Function** — called with `supabase.rpc(...)` (see `supabase/migrations/20261217150828_security_and_rpc.sql`):

| RPC | args | result |
|---|---|---|
| `create_group` | `p_name text, p_ride_id uuid = null` | `table(group_id, invite_code)` |
| `delete_my_account` | – | nothing; deletes the caller's account and data for good (ADR-023) |
| `block_rider` | `p_user_id uuid` | nothing; blocks a rider you have shared a group with and ends your shared groups. `P0002` for anyone else |
| `my_blocks` | – | `user_id`, `display_name` of the riders you blocked |
| `report_rider` | `p_user_id uuid, p_group_id uuid, p_reason text, p_details text = null` | nothing; 20 a day (`rate_limited`, 53400) |
| `join_group` | `p_invite_code text, p_ride_id uuid = null` | `uuid` group id; `null` if the code is unknown, the group closed, or a block is in the way (an error would undo the guess counter). 10 tries/min (`rate_limited`, 53400) |
| `leave_group` | `p_group_id uuid` | `void`; transfers leadership or closes the group |
| `group_member_profiles` | `p_group_id uuid` | members' display name, role, status, last_seen_at (members only) |
| `auto_join_nearby` | `p_ride_id uuid` | `table(group_id, group_name)` — one row when the rider was just put in a group (by their own match or another rider's), else none. Opt-in only; rules in docs/05 → Auto-join |

Still planned (Edge Function or RPC, decided at Stage 8): `transfer_leader`, `respond_suggestion`. Original Edge Function design kept for reference:

| action | body | result |
|---|---|---|
| `create` | `{ name, ride_id }` | `{ group_id, invite_code, invite_url }` |
| `join` | `{ invite_code, ride_id }` | `{ group_id }` (404 if closed/unknown) |
| `leave` | `{ group_id }` | `204` |
| `transfer_leader` | `{ group_id, user_id }` | `204` (leader only) |
| `respond_suggestion` | `{ suggestion_id, accept: bool, ride_id }` | `{ group_id \| null }` |

Invite URL: `https://track.repsi.app/g/#{invite_code}`; its page opens the app through `app.repsi.track://join/{invite_code}` or offers the download (docs/05 → Live group map). Join is rate-limited to stop code guessing; codes are 8 chars Crockford base32 (~10^12).
## send_group_signal — `POST /rest/v1/rpc/send_group_signal`

`{ p_group_id, p_signal, p_id }` → `204`. `p_signal`: `puncture`, `wait`, `break` or `go`; `p_id` is a UUID from the phone, so a repeat is harmless. Members of an active group only (`not_a_member`, 42501). 6 calls/min.

## Road notes — `POST /rest/v1/rpc/…` (ADR-037)

| function | body | result |
|---|---|---|
| `add_road_notes` | `{ p_notes: [{ id, kind, lat, lng, t }] }`, at most 50; `kind`: `dogs`, `bad_road`, `water`, `puncture` | `{ handled: [id], known: [id] }`. `handled` needn't be sent again. `known` ones were noted before within 75 m: that note stays and counts as confirmed. An id in neither went over 100 a day: try later |
| `road_notes_near` | `{ p_line: [[lat, lng], …], p_within_m }`: up to 2,000 points within 1,000 m, or one point within 20,000 m | `[{ id, kind, lat, lng, mine, days_ago, days_left }]`, at most 3,000, nearest first |
| `answer_road_note` | `{ p_id, p_still }` | `204`. Own note and `false`: deleted. Unknown id: nothing happens |

## Certificates (ADR-038)

`issue_certificate` `{ p_ride_id, p_show_route, p_title, p_points }` → `{ id, code, issued_at, rider_name, title, show_route, facts }`. A ride has one; asking again returns it. `p_points` is how many points the phone has. Errors: `ride_not_uploaded` (P0002), `ride_imported`, `ride_too_short` (22023), `rate_limited`. Reading and withdrawing: `select` and `delete` on `ride_certificates`, own rows.

`facts`: `started_at`, `ended_at`, `distance_m`, `moving_s`, `points`, `gaps` (of 2 minutes or more), `longest_gap_s`, `gap_m`, `fast_m` (faster than 80 km/h), `on_time_pct` (points received within 15 minutes of being recorded).

**certificate-view** — `POST /functions/v1/certificate-view` (**public**, no sign-in; deploy without JWT check like `share-view`). Body `{ "code": "…" }` as `text/plain`; dashes, small letters and O/I/L are forgiven. Answers `{ code, issued_at, name, title, facts, route: [[lat, lng], …] | null }`, or 404 `unknown`. 30 a minute per address. Page: `https://track.repsi.app/c/#CODE`.

## save_share, stop_share — `POST /rest/v1/rpc/…`

Called with the rider's JWT (ADR-019). The phone makes the token (32 random bytes, base64url, 43 characters) and the share id, so a link can be sent at once, even offline; the server only ever gets `sha256(token)`.

| function | body | result |
|---|---|---|
| `save_share` | `{ p_id, p_token_hash, p_ride_id \| null, p_minutes (1–10080), p_ends_with_ride, p_show_name, p_show_speed, p_show_route, p_show_arrival (default false) }` | `204`. Creates the link, or updates what it shows and the ride it follows; safe to repeat. `ride_not_uploaded`: upload the ride and call again |
| `stop_share` | `{ p_id }` | `204`. The link shows nothing from the next look on; safe to repeat |

Link: `https://track.repsi.app/live/#{token}`. The token sits after `#`, which browsers never send to a web server, so it reaches no access log.

## share-view — `POST /functions/v1/share-view` (**public**, no sign-in)

Body `{ "token": "…", "since": "<cursor of the last answer>" | null }` as `text/plain` (no extra CORS request). The page asks every few seconds while it is visible. It calls `public.share_view()` with the service role; nothing else can.

- Unknown, stopped and expired links all answer `404 { "error": { "code": "unavailable" } }`.
- 60 looks a minute per viewer and 600 per link, then `429`. The first look of a visit is logged with a keyed hash of the address.
- Privacy zone (`profiles.privacy_zone_m`, 300 m by default): no point within it of the start is ever sent (`hidden: true` while the rider is there). When the ride ends, points near its end are dropped too and everything is sent again (`full: true`).
- Answer:
```json
{ "state": "waiting | live | paused | finished", "now": "…Z", "cursor": "…Z", "expires_at": "…Z | null",
  "name": "Asha", "ride": "opaque id", "started_at": "…Z", "ended_at": null,
  "last_at": "…Z", "seen_at": "…Z", "hidden": false, "trail": true, "full": true,
  "points": [[12.9711, 77.5946, 1797648900000, 5]],
  "distance_m": 12400, "moving_s": 2400, "speed_mps": 6.1, "avg_mps": 5.2 }
```
`points` are `[lat, lng, time in ms, accuracy in m]` since the cursor. `name`, the numbers and the trail are left out when the rider turned them off; without the trail only the latest position is sent. `seen_at` is the last time the phone was in touch. A link that ends with its ride says `finished`, without a place, for ten minutes and then stops existing; with `safe: true` (the rider said they reached safely) for twelve hours after the end. Links that show it also get `battery`, `charging` and `eta` while the ride goes on (ADR-039).

## sos — `POST /functions/v1/sos` (**not built**)

SOS works on the phone: the app opens the SMS app with the message filled in (ADR-032). This is the design for sending from our server, should REPSI get an SMS provider (ADR-010).

| action | body | effect |
|---|---|---|
| `trigger` | `{ ride_id?, lat, lng, acc, t }` | create `sos_events`, create 24 h `purpose=sos` share, SMS + push each emergency contact with link. Returns `{ sos_id }` |
| `cancel` | `{ sos_id }` | mark cancelled, send "false alarm" SMS if already sent |
| `resolve` | `{ sos_id }` | mark resolved, revoke SOS share |

App applies a 10 s countdown before calling `trigger`. If offline, the SMS app stays the way.

## discovery-tick (internal, planned for Stage 8)

Invoked by `pg_cron` every 15 s with a secret header; not callable by users. Runs matching (doc 05).

## Realtime channels

| Channel | Who can join | Events |
|---|---|---|
| `group:{group_id}:{epoch}` (private; take the name from `group_live`) | current members, listening only | `pos` (one member as in `group_live`, without `name` and `role`, plus `now`), `member` {user_id, status}: someone joined, left or finished, so ask `group_live` again |
| `user:{user_id}` (private, planned for Stage 8) | that user | `suggestion` {suggestion_id, count, distance_bucket, direction, names[]}, `group_event` |
| `share:{share_id}` | not used: live links poll `share-view` (ADR-019) | – |
