# 06 — API contracts

All Edge Functions require a user JWT (`Authorization: Bearer`) unless marked **public**. Request/response bodies are JSON (sync-points accepts `Content-Encoding: gzip`). Errors: `{ "error": { "code": "string", "message": "string" } }` with 4xx/5xx.

Direct PostgREST (RLS-protected) is used for: own profile, emergency contacts, devices, own rides/history, own shares list, blocks, reports.

## sync_ride — `POST /rest/v1/rpc/sync_ride`

**SQL function (security definer, ADR-014), not an Edge Function** — called with `supabase.rpc('sync_ride', params: {p_ride, p_points})` and the rider's JWT. Migration: `supabase/migrations/20261218045402_sync_ride.sql`. Smoke test: `supabase/tests/sync_smoke.sql`.

```json
{
  "p_ride": { "id": "uuidv7", "status": "recording", "started_at": "…Z", "ended_at": null,
              "summary": { "distance_m": 0, "moving_time_s": 0, "…": "…" }, "discovery_enabled": false },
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
Rate limit: 30 calls/min/user (`rate_limited`, 53400).

## my_ride_history — `POST /rest/v1/rpc/my_ride_history`

SQL function, security invoker (rides RLS applies). `{ "p_limit": 100 }` (1–500) → the caller's finished rides, newest first: `id, started_at, ended_at, distance_m, moving_time_s, elapsed_time_s, avg_speed_mps, max_speed_mps, elevation_gain_m, elevation_loss_m, calories_kcal, route_geojson` (LineString simplified to ~3 m, 6 decimals). The app merges these with rides on the phone (the phone's copy wins).

## live-update — `POST /functions/v1/live-update`

```json
{ "ride_id": "uuid", "lat": 12.97, "lng": 77.59, "acc": 6.5, "spd": 6.1, "hdg": 84,
  "t": "…Z", "status": "active", "discovery": true }
```
Effects: upsert `live_positions`, append to `recent_track`, update `group_members.last_seen_at/status`, broadcast to `group:{id}` for each active group and `share:{id}` for each live share (privacy zone applied). Rate limit: 1 req / 2 s / user. Response `204`.

## groups

**Implemented as SQL RPCs (security definer), not an Edge Function** — called with `supabase.rpc(...)` (see `supabase/migrations/20261217150828_security_and_rpc.sql`):

| RPC | args | result |
|---|---|---|
| `create_group` | `p_name text, p_ride_id uuid = null` | `table(group_id, invite_code)` |
| `join_group` | `p_invite_code text, p_ride_id uuid = null` | `uuid` group id; `P0002` if unknown/closed; refuses if blocked |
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

Invite URL: `https://track.repsi.app/g/{invite_code}` → app link / store fallback. Join is rate-limited (10/min) to stop code guessing; codes are 8 chars Crockford base32 (~10^12).

## shares — `POST /functions/v1/shares`

| action | body | result |
|---|---|---|
| `create` | `{ ride_id, expires_in: "1h"\|"4h"\|"24h"\|"ride_end", show_name, show_speed, show_route }` | `{ share_id, url, expires_at }` — `url` contains the raw token, shown once |
| `revoke` | `{ share_id }` | `204`; broadcasts `revoked` on `share:{id}` |

Token: 32 random bytes, base64url (43 chars). Stored as `sha256(token)`.

## share-view — `GET /functions/v1/share-view?token=…` (**public**)

- Look up by `sha256(token)`; reject if missing, revoked, expired → `404 { "error": { "code": "unavailable" } }` (same response for all cases).
- Log access (hashed IP), rate limit 60/min per IP and 600/min per share.
- Response:
```json
{ "rider": { "name": "Asha", "avatar_url": "…signed, 10 min…" },
  "position": { "lat": 0, "lng": 0, "t": "…Z", "spd": 6.1 },
  "route": "encoded polyline (privacy-trimmed)",
  "ride": { "status": "active", "distance_m": 12400, "started_at": "…Z" },
  "realtime": { "channel": "share:{id}", "jwt": "…short-lived (15 min), channel-scoped…" },
  "expires_at": "…Z" }
```
Fields absent when the owner disabled them. Page re-calls `share-view` to refresh JWT.

## sos — `POST /functions/v1/sos`

| action | body | effect |
|---|---|---|
| `trigger` | `{ ride_id?, lat, lng, acc, t }` | create `sos_events`, create 24 h `purpose=sos` share, SMS + push each emergency contact with link. Returns `{ sos_id }` |
| `cancel` | `{ sos_id }` | mark cancelled, send "false alarm" SMS if already sent |
| `resolve` | `{ sos_id }` | mark resolved, revoke SOS share |

App applies the 10 s countdown before calling `trigger`. If offline: app falls back to opening the native SMS composer prefilled with coordinates (user presses send — OS requirement).

## discovery-tick (internal)

Invoked by `pg_cron` every 15 s with a secret header; not callable by users. Runs matching (doc 05), group status maintenance, stale `live_positions` cleanup.

## Realtime channels

| Channel | Who can join | Events |
|---|---|---|
| `group:{group_id}` (private) | current members | `pos` {user_id, lat, lng, spd, hdg, acc, t}, `member` {user_id, status}, `group` {status, leader_id} |
| `user:{user_id}` (private) | that user | `suggestion` {suggestion_id, count, distance_bucket, direction, names[]}, `group_event` |
| `share:{share_id}` | holder of share JWT | `pos`, `ride` {status}, `revoked` |
