# 05 — Group discovery and group lifecycle

## Principle

Discovery runs **on the server** over `live_positions`. Phones only publish their position (which they already do for live sharing) and receive suggestions. Thresholds live in a `discovery_config` row so they can be tuned without an app release.

You cannot know a rider's future route. "Similar route" therefore means **similar recent track + same heading + close now**, sustained for a while.

## Candidate pairs (every 15 s, `discovery-tick` via pg_cron)

Eligible riders: `live_positions` where `discovery_enabled`, `status = 'active'`, `recorded_at > now() - 20 s`, `speed > 2 m/s`, rider not already in an active group (unless that group `accepts_discovery`), and outside their own privacy zone.

```sql
select a.user_id as a, b.user_id as b
from live_positions a
join live_positions b
  on a.user_id < b.user_id
 and st_dwithin(a.geog, b.geog, :near_m)                       -- 300 m, GiST index
where <both eligible>
  and abs(((a.heading_deg - b.heading_deg + 540)::int % 360) - 180) <= :max_heading_deg   -- 30°
  and abs(a.speed_mps - b.speed_mps) <= :max_speed_diff_mps                               -- 10 km/h ≈ 2.8
  and not exists (select 1 from blocks where (blocker_id, blocked_id) in ((a.user_id,b.user_id),(b.user_id,a.user_id)));
```

### Route similarity check (on candidate pairs only)

Compare the last ~2 minutes of each rider's `recent_track`, after shifting for the gap between them (one rider may be 200 m behind on the same road):

- Take the trailing rider's last 2 min and the leader's track over the same *path length*.
- `st_hausdorffdistance(a_track::geometry, b_track::geometry)` in a local metric projection (transform to UTM zone of the point, or use `st_frechetdistance` for order sensitivity).
- Similar if Fréchet/Hausdorff ≤ 50 m.

Riders on parallel streets 150 m apart fail this; riders on the same road pass even if one is 250 m behind.

### Persistence (avoid flicker)

`discovery_pair_state(a, b, first_seen_at, last_seen_at, hits)`. A pair becomes a **match** when it passes on ≥ 4 consecutive ticks (≈ 60 s). A miss resets `hits`. Pairs unseen for 60 s are deleted.

### From matches to suggestions

1. Build connected components of matched pairs (A~B, B~C ⇒ {A,B,C}).
2. If any member of the component is in an active group with `accepts_discovery`, the suggestion targets that group; otherwise it proposes a new group.
3. Insert `discovery_suggestions` (expires in 3 min) + `discovery_suggestion_riders`; push via FCM + broadcast on `user:{id}`.
4. Suggestion content is **coarse**: number of riders, approximate distance bucket (<100 m, ~200 m, ~300 m), relative position (ahead/behind), first names. No coordinates.
5. Cooldown: after a decline, do not suggest the same pair again for 30 min; after 3 declines in a ride, stop suggesting for that ride.

### Forming the group

- New group: formed when ≥ 2 riders accept. Name auto-generated ("Morning ride · MG Road"), leader = earliest accepter. Later accepters join it.
- Existing group: accepter joins directly.
- Only after joining do riders see each other's precise live positions.

## Auto-join (opt-in, ADR-015)

Suggestions above ask first. Auto-join skips the question, so it needs consent on both sides:

- **Rider:** Settings → Privacy → *Auto-join nearby groups* (`profiles.auto_join_nearby`). Off by default; only possible while *Let nearby riders find me* is on (DB check constraint). Turning discovery off turns it off.
- **Ride:** *Find riders heading my way* on the start screen (`rides.discovery_enabled`, FR-24). Off by default; a ride with it off is never matched, for the caller or the other rider.
- **Group:** `cycling_groups.accepts_auto_join` (needs `accepts_discovery`). Groups formed by auto-join accept it; manual groups default to off.

**Match rules** — same as discovery, applied by `public.auto_join_nearby(p_ride_id)`:

| Rule | Value |
|---|---|
| Both rides `recording`, newest uploaded point ≤ 90 s old | sync uploads every 30 s |
| Distance between newest points | ≤ 300 m |
| Moving | ≥ 2 m/s average over the last 2 min (both riders) |
| Direction (first → last point, last 2–3 min) | within 30° |
| Same road | every point of one rider's last 2 min lies within 50 m of the other's last 3 min track (works for a rider up to ~250 m behind; parallel streets fail) |
| Not already in a group | a rider in any active group is not auto-joined |
| Hidden start zone | neither rider is still inside their `privacy_zone_m` around the ride start. `rides.start_point` is only written when a ride finishes, so while recording the start is the first uploaded point |
| Blocks | no block either way with the rider or any member of their group |
| Left a group this ride | not auto-joined again for the rest of that ride; never back into a group they left |

**Outcome:** a nearby group that accepts auto-join is preferred over a lone rider, then the closest match wins. If the match is in such a group, the caller joins it. If neither is in a group and both opted in, a new group is made ("Ben & Asha ride", leader = the rider already there, `origin = 'discovery'`, accepts auto-join). The other rider is told on their next check (`group_members.announced`). An advisory lock runs one match at a time, so two riders can't put each other in two groups.

**App:** `AutoJoinController` calls the RPC every 30 s while a ride is recording, online and opted in. The live ride screen shows *Riding with "…" — joined automatically* with **Leave**. V1 tells the rider in the app only (no push); push comes with FCM in Stage 8.

**V1 vs Stage 8:** V1 matches on uploaded `ride_points` (no `live_positions` yet) and only when a rider's app asks. Stage 8 moves the same rules into `discovery-tick` over `live_positions` with the GiST index, which scales beyond a few hundred riders.

Smoke test: `supabase/tests/auto_join_smoke.sql` (7 throwaway riders, 26 checks: same road, parallel street, oncoming, no consent, discovery off for the ride, start zone, block, leave, rate limit). Passed on Track 2026-12-18. Also run end to end in the app on an Android 16 emulator the same day with one simulated rider: joined 19 s after the rider appeared, Leave worked in one tap, and the app was not put back in a group over the next 100 s with that rider still 150 m away. Not yet tried with two real phones. The RPC allows 10 calls a minute per rider (`private.rate_hits`).

## Group lifecycle

| Event | Rule (configurable) |
|---|---|
| No live update for 60 s | member `offline`; others see last position + "1 min ago" |
| Update resumes | back to `active`; broadcast "reconnected" |
| Offline for 15 min | member `left` (auto); notified when back online |
| Ride paused | `paused`; not removed |
| Ride finished | `finished` |
| User leaves | `left` immediately |
| Discovery group, rider > 2 km from every other active member for 5 min | suggest "You've split from the group — leave?" (no auto-removal in V1) |
| Leader leaves/finishes | leadership passes to longest-standing active member |
| No `active`/`paused` member for 30 min, or all `finished`/`left` | group `closed` |

These run in the same `discovery-tick` job (cheap updates over `group_members` joined with `live_positions`).

## Why not on-device discovery (BLE / phone-to-phone)?

Requires both phones to scan constantly (battery), doesn't work across 300 m reliably, can't be tuned centrally, and leaks presence to anyone nearby. Server-side is simpler and privacy-controllable.

## Testing discovery without many people

`tools/gpx-replay`: a script that takes N GPX files plus time offsets and drives N test accounts through `live-update` (service-role only in local Supabase, or via test-user JWTs). Scenarios to keep as fixtures:

1. Three riders converge on one road → one group of 3.
2. Same road, opposite direction → no match.
3. Parallel roads 150 m apart → no match.
4. Rider turns off after 5 min → split prompt.
5. Rider in tunnel (60 s gap) → offline then active, stays in group.
6. Rider blocked by another → never matched.
