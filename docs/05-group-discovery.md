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
