# 05 — Group discovery and group lifecycle

## Principle

Discovery runs **on the server** over `live_positions`. Phones only upload their ride (which they already do) and receive suggestions. The matching below is planned for Stage 8; auto-join, the group map and invite links are built. Thresholds live in a `discovery_config` row so they can be tuned without an app release.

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

- **Rider:** Settings → Privacy → *Auto-join nearby groups* (`profiles.auto_join_nearby`). Off by default; only possible while *Match me with riders on my route* is on (DB check constraint). Turning discovery off turns it off.
- **Ride:** *Auto-join on this ride* on the start screen (`rides.discovery_enabled`, FR-24), shown only to riders with auto-join on, until Stage 8 adds suggestions. Off by default; a ride with it off is never matched, for the caller or the other rider.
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

**V1 vs Stage 8:** V1 matches on uploaded `ride_points` (`live_positions` holds only riders who are in a group) and only when a rider's app asks. Stage 8 moves the same rules into `discovery-tick` over `live_positions` with the GiST index, which scales beyond a few hundred riders.

Smoke test: `supabase/tests/auto_join_smoke.sql` (7 throwaway riders, 26 checks: same road, parallel street, oncoming, no consent, discovery off for the ride, start zone, block, leave, rate limit). Passed on Track 2026-12-18. Also run end to end in the app on an Android 16 emulator the same day with one simulated rider: joined 19 s after the rider appeared, Leave worked in one tap, and the app was not put back in a group over the next 100 s with that rider still 150 m away. Not yet tried with two real phones. The RPC allows 10 calls a minute per rider (`private.rate_hits`).

## Live group map (Stage 7, ADR-021)

Members of a group see each other move, on the group's screen and on the map of the live ride screen (there for up to three groups at once).

**Who sees what.** Only current members, and only while the rider has a ride running. A place goes to *every* active group the rider is in; the join and create sheets say so. Within the rider's privacy zone of the ride's start the others see "Riding, place hidden near their start" and no marker. When the ride ends, the place is deleted at once.

**How it travels.**

```mermaid
sequenceDiagram
  participant A as Asha's phone
  participant P as Postgres
  participant R as Realtime (private channel)
  participant B as Ben's phone
  B->>P: group_live(group) → members, places, channel name
  B->>R: listen on group:{id}:{epoch} (policy: current member)
  A->>P: sync_ride(ride, points)
  P->>P: publish_live: live_positions, hidden start zone
  P->>R: pos {place, speed, status}
  R-->>B: pos
  P-->>A: {acked, followed: true} → upload every 4 s
```

`group_live` gives the whole picture; the channel only carries changes. The app asks for the picture again when the channel opens or drops, when someone joins, leaves or finishes, when the app or the network comes back, and every 30 s in case a message got lost. With the app in the background it neither asks nor listens; the rider's own uploads go on.

A channel that stays down is opened anew after 5, 10, 20 and then every 30 s. The Realtime library does that by itself after a lost connection, but not when the server refused the channel (expired sign-in, or Realtime still starting up after days without listeners). Until it is back, the map moves every 30 s.

**What members read** (decided on the phone, from the last contact on the server's clock):

| State | Rule | Shown as |
|---|---|---|
| Riding | in touch within the last 60 s | speed, "350 m away" (straight line from you) |
| Standing still | in touch, but no new place for 60 s | "Standing still" |
| Paused | ride paused | "Paused" |
| Offline | no contact for over 60 s | grey marker at the last place, "Offline, seen 4 min ago" |
| Offline for 2 h | | still listed, place gone |
| Offline for 12 h | | "Not riding" |
| Finished | ride ended in the last 12 h | "Finished" |
| Not riding | no ride running | "Not riding" |

**Invite links.** `https://track.repsi.app/g/#CODE`. The code sits after `#`, so it reaches no web server log. The page (`app/web/g/`) opens the app (`app.repsi.track://join/CODE`) or offers the download. Opening a link never joins by itself: the app shows who will see what, and the rider taps Join. Somebody who isn't signed in signs in first and then lands on that screen. Android opens the link straight in the app once `track.repsi.app` serves an `assetlinks.json` with the release certificate's fingerprint (not done yet); until then the page's button does it.

Smoke test: `supabase/tests/group_live_smoke.sql` (4 throwaway riders, 39 checks: member, stranger, ex-member and anon; hidden start zone; silence and return; the channel; limits). All 39 passed on Track 2026-12-19. On a day when Realtime has no message table yet, G16 and G30 are skipped.

Tried the same day with two riders on an Android 16 emulator: the app, and a second rider simulated through `sync_ride`.

| What | Result |
|---|---|
| Near the start | place hidden up to 290 m, shown from 310 m |
| Riding | upload every 4 s, one request each; the other rider moves on the map every 3 to 4 s |
| Other rider silent for 60 s | offline, last place kept, still a member; back within seconds |
| Own phone offline for 80 s | recording went on; 37 points caught up within about 4 s of reconnecting, and the channel came back by itself |
| Channel refused twice | the app opened it again by itself |
| Non-member on a real socket | refused; a public channel of the same name hears nothing |
| Ex-member, still connected | hears that they left, then nothing |
| Faked place sent by a member, by someone not signed in | reached nobody |

Not yet tried: three real phones on the road, and the battery cost of uploading every 4 s.
### Signals (ADR-040)

`send_group_signal` stores one of four signals. Members who are recording get it in the answer to their next `sync_ride` call, for 10 minutes, each id once per phone. Nobody gets signals from before they joined, from someone who left, or from someone they blocked or who blocked them. The live ride screen has the button when the rider is in an active group.

## Group lifecycle

| Event | Rule |
|---|---|
| No contact for 60 s | member shown `offline` with the last place and its age |
| Contact resumes | back to `active` or `paused` with the first upload |
| Silent for longer | stays a member. Nobody is removed for being silent |
| Ride paused | `paused`; not removed |
| Ride finished | `finished`, then "Not riding" after 12 h; still a member for the next ride |
| User leaves | `left` immediately; the channel gets a new name, so their phone can't go on listening |
| Leader leaves | leadership passes to the longest-standing member |
| Last member leaves | group `closed` |
| Discovery group, rider > 2 km from every other active member for 5 min | planned: suggest "You've split from the group — leave?" (no auto-removal in V1) |

An earlier version of this table removed members after 15 minutes offline and closed groups after 30 minutes without riders. Both were dropped (ADR-021): a tunnel, a dead battery or a long lunch must not cost anyone the group.

## Why not on-device discovery (BLE / phone-to-phone)?

Requires both phones to scan constantly (battery), doesn't work across 300 m reliably, can't be tuned centrally, and leaks presence to anyone nearby. Server-side is simpler and privacy-controllable.

## Testing discovery without many people

`tools/gpx-replay` (planned, the folder is still empty): a script that takes N GPX files plus time offsets and drives N test accounts through `sync_ride` with test-user JWTs. Until it exists, a second rider is simulated from the SQL editor by calling `sync_ride` as a throwaway user, the way the smoke tests do. Scenarios to keep as fixtures:

1. Three riders converge on one road → one group of 3.
2. Same road, opposite direction → no match.
3. Parallel roads 150 m apart → no match.
4. Rider turns off after 5 min → split prompt.
5. Rider in tunnel (60 s gap) → offline then active, stays in group.
6. Rider blocked by another → never matched.

## Popular routes and group journeys (ADR-027)
Not part of discovery and not switched on by it. Popular routes have their own opt-in (`profiles.share_popular`, off by default) and only ever show counts per grid cell with at least 3 different riders, never who. The hidden start and finish (at least 300 m) are cut off every route before it counts. A group journey shows its members' kilometres along the route to the group's current members only, as first names and totals, never places.

