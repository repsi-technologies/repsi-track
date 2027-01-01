# 03 — Database design (Postgres + PostGIS on Supabase)

Conventions: `uuid` primary keys (UUIDv7 from client for rides/points, `gen_random_uuid()` elsewhere); `timestamptz` in UTC; `created_at`/`updated_at` on mutable tables (trigger-maintained); RLS enabled on every table. Geometry stored as `geography(Point, 4326)` for distance-in-metres queries.

Changes from the original table list:
- `ride_statistics` merged into `rides` (1:1, no reason to split).
- `ride_locations` renamed `ride_points`; added `live_positions` (one hot row per active rider).
- `group_discovery` split into a preference on `profiles` + `discovery_suggestions`.
- Added `blocks` and `sos_events`. Deferred: `friends`, `notifications` (push only in V1).

## ER overview

```mermaid
erDiagram
  profiles ||--o{ emergency_contacts : has
  profiles ||--o{ devices : has
  profiles ||--o{ rides : records
  profiles ||--o{ bikes : owns
  bikes ||--o{ rides : "ridden on"
  rides ||--o{ ride_points : contains
  profiles ||--o| live_positions : "current"
  rides ||--o{ location_shares : "shared via"
  location_shares ||--o{ share_access_logs : logs
  cycling_groups ||--o{ group_members : has
  profiles ||--o{ group_members : joins
  rides ||--o{ group_members : "ride in group"
  discovery_suggestions ||--o{ discovery_suggestion_riders : includes
  profiles ||--o{ sos_events : triggers
  profiles ||--o{ blocks : blocks
  profiles ||--o{ reports : files
```

## Tables

```sql
create extension if not exists postgis;
-- pg_cron: not installed; planned for Stage 8 (discovery-tick)

-- profiles: 1:1 with auth.users
create table profiles (
  id uuid primary key references auth.users on delete cascade,
  display_name text not null check (char_length(display_name) between 2 and 40),
  avatar_path text,
  experience text check (experience in ('beginner','intermediate','professional')),
  bike_type text check (bike_type in ('road','mountain','hybrid','electric','other')),
  weight_kg numeric(5,1) check (weight_kg between 25 and 250),
  discovery_enabled boolean not null default false,
  auto_join_nearby boolean not null default false,   -- ADR-015; check: needs discovery_enabled
  privacy_zone_m int not null default 300 check (privacy_zone_m between 0 and 1000),
  share_popular boolean not null default false,       -- ADR-027: adds finished rides to the anonymous popular-routes layer
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table emergency_contacts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  name text not null,
  phone_e164 text not null check (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  email text,
  created_at timestamptz not null default now()
);
-- max 5 per user enforced by trigger

create table devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  platform text not null check (platform in ('android','ios')),
  fcm_token text,
  manufacturer text, model text, os_version text, app_version text,
  last_seen_at timestamptz not null default now(),
  unique (user_id, fcm_token)
);

create table rides (
  id uuid primary key,                         -- client UUIDv7
  user_id uuid not null references profiles on delete cascade,
  status text not null check (status in ('recording','paused','finished','discarded')),
  started_at timestamptz not null,
  ended_at timestamptz,
  start_point geography(Point,4326),   -- written when the ride finishes; null while recording
  end_point geography(Point,4326),
  distance_m double precision not null default 0,
  moving_time_s int not null default 0,
  elapsed_time_s int not null default 0,
  avg_speed_mps real, max_speed_mps real,
  elevation_gain_m real, elevation_loss_m real,
  calories_kcal int,
  route geography(LineString,4326),            -- simplified track, built on finish
  discovery_enabled boolean not null default false,
  title text check (title is null or char_length(title) between 1 and 80),  -- the rider's name for it (ADR-025); null = unnamed
  bike_id uuid references bikes on delete set null,  -- ADR-026; only one of the rider's own bikes (trigger)
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index rides_user_started_idx on rides (user_id, started_at desc);
create unique index one_active_ride_per_user on rides (user_id) where status in ('recording','paused');

-- the rider's bikes (ADR-026); ids made on the phone
create table bikes (
  id uuid primary key,
  user_id uuid not null references profiles on delete cascade,
  type text not null check (type in ('road','gravel','mtb','hybrid','tt','ebike','fixie','folding','kids','other')),
  brand text not null default '', model text not null default '', nickname text not null default '',  -- ≤ 40 chars each
  photo_path text,                             -- {user_id}/{bike_id}.jpg in the private bucket bike-photos
  is_default boolean not null default false,   -- unique per user where true
  service jsonb,                               -- reminders the rider changed (ADR-033); null: the usual ones; ≤ 4000 bytes
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
-- at most 50 per rider (trigger)

-- a trip over many rides, alone or with a group (ADR-027)
create table journeys (
  id uuid primary key,
  user_id uuid not null default auth.uid() references profiles on delete cascade,
  group_id uuid references cycling_groups on delete set null,
  name text not null,                          -- 1–60 chars
  from_label text not null, from_lat double precision not null, from_lng double precision not null,
  to_label text not null, to_lat double precision not null, to_lng double precision not null,
  route_coords jsonb not null,                 -- [[lng, lat], …] from the cycling router, 2–20 000 points
  route geography(LineString,4326),            -- built from route_coords by trigger
  distance_m double precision not null,
  starts_on date not null, finish_by date not null,   -- finish_by >= starts_on
  status text not null default 'active' check (status in ('active','ended')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
-- 20 active per rider (trigger)

-- answers of the public router / place search, for the route-plan Edge Function only
-- Garmin (ADR-028); written by the garmin Edge Function only
create table garmin_links (user_id uuid primary key references profiles on delete cascade,
  garmin_user_id text not null unique, access_token text not null, refresh_token text,
  access_expires_at timestamptz, connected_at timestamptz not null default now());
create table garmin_oauth_states (state text primary key, user_id uuid not null references profiles on delete cascade,
  code_verifier text not null, created_at timestamptz not null default now());
create table garmin_inbox (id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade, summary_id text not null,
  file_path text not null,                     -- {user_id}/{summary}.fit in the private bucket garmin-files
  start_time timestamptz, name text,
  status text not null default 'pending' check (status in ('pending','imported','skipped')),
  created_at timestamptz not null default now(), unique (user_id, summary_id));

create table route_cache (key text primary key, body jsonb not null, created_at timestamptz not null default now());

create table ride_points (
  id uuid primary key,                         -- client UUIDv7 → idempotent upload
  ride_id uuid not null references rides on delete cascade,
  user_id uuid not null references profiles on delete cascade,   -- denormalised for RLS speed
  recorded_at timestamptz not null,
  geog geography(Point,4326) not null,
  accuracy_m real not null,
  altitude_m real, speed_mps real, heading_deg real,
  source text not null default 'phone' check (source in ('phone','replay','repsi_hw')),
  received_at timestamptz not null default now()
);
create index ride_points_ride_time_idx on ride_points (ride_id, recorded_at);
-- no spatial index needed here: spatial queries run on live_positions / recent tracks

-- hot table: one row per rider in a group and on a ride, overwritten by sync_ride (ADR-021)
create table live_positions (
  user_id uuid primary key references profiles on delete cascade,
  ride_id uuid not null references rides on delete cascade,
  geog geography(Point,4326),                  -- null inside the hidden start zone, or no GPS fix yet
  hidden boolean not null default false,       -- inside the hidden start zone
  speed_mps real, heading_deg real, accuracy_m real,
  recorded_at timestamptz,                     -- when the place was recorded
  seen_at timestamptz not null default now(),  -- last contact with the phone
  status text not null check (status in ('active','paused')),
  discovery_enabled boolean not null default false,
  recent_track geography(LineString,4326)      -- for Stage 8, not filled yet
);
create index live_positions_geog_idx on live_positions using gist (geog);
create index live_positions_disc_idx on live_positions (discovery_enabled, recorded_at);

create table cycling_groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 40),
  invite_code text not null unique,            -- 8 chars, crockford base32
  leader_id uuid not null references profiles,
  origin text not null check (origin in ('manual','discovery')),
  status text not null default 'active' check (status in ('active','closed')),
  accepts_discovery boolean not null default false,
  accepts_auto_join boolean not null default false, -- ADR-015; check: needs accepts_discovery
  live_epoch int not null default 0,           -- part of the Realtime channel's name; +1 when someone leaves (ADR-021)
  created_by uuid not null references profiles,
  created_at timestamptz not null default now(),
  closed_at timestamptz
);

create table group_members (
  group_id uuid not null references cycling_groups on delete cascade,
  user_id uuid not null references profiles on delete cascade,
  ride_id uuid references rides on delete set null,
  role text not null default 'member' check (role in ('leader','member')),
  status text not null default 'active'
    check (status in ('active','paused','offline','finished','left')),
  joined_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  left_at timestamptz,
  joined_via text not null default 'invite' check (joined_via in ('invite','auto')),
  announced boolean not null default true,  -- false until an auto-joined rider has been told
  primary key (group_id, user_id)
);
create index group_members_user_idx on group_members (user_id) where status <> 'left';

-- who has a group's map open, so riders upload more often (ADR-021)
create table private.group_looks (
  group_id uuid not null references cycling_groups on delete cascade,
  user_id uuid not null references profiles on delete cascade,
  looked_at timestamptz not null,
  primary key (group_id, user_id)
);

create table discovery_suggestions (
  id uuid primary key default gen_random_uuid(),
  target_group_id uuid references cycling_groups,   -- null = would create new group
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  status text not null default 'open' check (status in ('open','formed','expired'))
);
create table discovery_suggestion_riders (
  suggestion_id uuid not null references discovery_suggestions on delete cascade,
  user_id uuid not null references profiles on delete cascade,
  response text not null default 'pending' check (response in ('pending','accepted','declined')),
  responded_at timestamptz,
  primary key (suggestion_id, user_id)
);

create table location_shares (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  ride_id uuid references rides on delete cascade,   -- null = "my current ride, whichever"
  token_hash bytea not null unique,                  -- sha256(token); raw token never stored
  show_name boolean not null default true,
  show_speed boolean not null default false,
  show_route boolean not null default true,
  purpose text not null default 'share' check (purpose in ('share','sos')),
  ends_with_ride boolean not null default false,     -- "until the ride ends"; expires_at is then a safety stop
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);

create table share_access_logs (
  id bigint generated always as identity primary key,
  share_id uuid not null references location_shares on delete cascade,
  accessed_at timestamptz not null default now(),
  ip_hash bytea,                                     -- keyed hash (HMAC); can't be turned back into an address
  user_agent text
);

create table sos_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  ride_id uuid references rides,
  geog geography(Point,4326),
  status text not null check (status in ('sent','cancelled','resolved')),
  share_id uuid references location_shares,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

create table blocks (
  blocker_id uuid not null references profiles on delete cascade,
  blocked_id uuid not null references profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id)
);

create table reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references profiles on delete cascade,
  reported_id uuid not null references profiles on delete cascade,
  group_id uuid references cycling_groups,
  reason text not null,
  details text,
  status text not null default 'open',
  created_at timestamptz not null default now()
);
```

## Row Level Security summary

Helper: `is_group_member(g uuid)` — `security definer`, stable, checks `group_members` for `auth.uid()` with status ≠ `left`.

| Table | select | insert / update / delete |
|---|---|---|
| profiles | self; group co-members (display_name, avatar only via view `public_profiles`) | self |
| emergency_contacts | self | self |
| devices | self | self |
| rides | self | self; `bike_id` must be one of the rider's bikes |
| bikes | self | self (`bikes_all_self`) |
| journeys | owner; current members of its group | owner; `group_id` only a group the owner is in |
| route_cache | nobody (service role only) | nobody |
| storage `bike-photos` | own folder `{uid}/…` | own folder |
| garmin_links, garmin_oauth_states | nobody (service role only; tokens) | nobody |
| garmin_inbox | self | update `status` of own rows; rows made by the `garmin` function |
| storage `garmin-files` | own folder `{uid}/…` | nobody (the `garmin` function) |
| ride_points | self | via `sync_ride()` only (security definer, checks `auth.uid()`; ADR-014) |
| live_positions | self; co-members of an active group, for 2 hours after the last contact. Inside the hidden start zone the row holds no place at all | via `sync_ride()` only (`private.publish_live`) |
| cycling_groups | members | create: authenticated; update: leader |
| group_members | members of same group | via `create_group`, `join_group`, `leave_group`, `auto_join_nearby` |
| discovery_* | own rows | function only |
| road_notes, road_note_votes | nobody; only through `road_notes_near()`, which never says who wrote a note | via `add_road_notes()`, `answer_road_note()` |
| ride_certificates | self; anyone with the code through the `certificate-view` function | made by `issue_certificate()`; delete: self |
| group_signals | nobody; comes with the answer of `sync_ride()` | via `send_group_signal()` |
| location_shares | self | self, through `save_share()` / `stop_share()`; the phone makes the token and sends only its hash (ADR-019) |
| share_access_logs | owner of the share | function only |
| sos_events | self | function only |
| blocks | self | insert through `block_rider()`, which also ends shared groups; delete: self |
| reports | self | via `report_rider()` only |

Server functions for rides: `sync_ride(p_ride, p_points)` (upload, rate-limited to 30 calls/min/user via `private.rate_hits`) and `my_ride_history(p_limit)` (security invoker; finished rides with a simplified GeoJSON route). Both are executable by `authenticated` only.

Server functions for live links (ADR-019): `save_share(…)` and `stop_share(p_id)` run as the rider (security invoker, RLS applies). `share_view(p_token_hash, p_since, p_ip_hash, p_user_agent)` is security definer and executable by `service_role` only: the `share-view` Edge Function is its one caller. Look counters live in `private.share_hits`.

Server functions for routes (ADR-027): `popular_cells(box)` (security definer; finished routes of riders with `share_popular`, each without its first and last `greatest(privacy_zone_m, 300)` metres, counted per grid cell; only cells with ≥ 3 different riders; 20 calls/min), `journey_progress(journey)` (security definer; km per rider of the journey's group, first names only; null for outsiders), `route_quota()` (10 planner calls/min, for the Edge Function). Index `rides_route_gist` on finished routes.

Server functions for the group map (ADR-021): `sync_ride` calls `private.publish_live(ride)`, which updates `live_positions` and broadcasts to the rider's groups; no rider can call it. `group_live(p_group_id)` is security definer, for `authenticated`, and answers null to anyone who isn't a current member.

Road notes, certificates, arrival and signals (ADR-037 to ADR-040, migrations `20270101…`; smoke test `supabase/tests/ride_extras_smoke.sql`):
- `road_notes(id, user_id, kind, geog, noted_at, expires_at, is_public)` and `road_note_votes(note_id, user_id, still, voted_at)`. `is_public` is set by `private.release_road_notes` when the writer's ride has finished (trigger `rides_release_notes` on its start and end point), and only outside the hidden start and finish of that ride.
- `ride_certificates(id, ride_id unique, user_id, code unique, rider_name, title, facts jsonb, show_route, route, issued_at)`. `certificate_view(code, ip_hash)` is for `service_role` only.
- `rides` gets `battery_pct`, `charging`, `eta_at` (only during the ride) and `reached_safely`; `location_shares` gets `show_arrival` (default false).
- `group_signals(id, group_id, user_id, signal, created_at)`; `private.signals_for(rider)` picks what `sync_ride` returns.

`anon` gets **no** grants on any table. Realtime channel authorization is one select policy on `realtime.messages`, `group_members_listen`: a current member may listen on the exact channel name `group:{id}:{live_epoch}` of an active group. There is no insert policy, so phones can't send.

## Retention

- `ride_points` for finished rides: kept (needed for history/GPX). Revisit if storage grows; `rides.route` is the simplified copy.
- `live_positions`: the row is deleted when the ride ends. If the phone goes silent, members see its last place for 2 hours; the row itself goes after 12 hours, when somebody opens a group map (no cron job).
- `realtime.messages` (what was broadcast to groups, including places): Supabase keeps it for 3 days and then drops that day's table. Only current members could read it, and the app never does.
- `share_access_logs`: 90 days.
- `group_signals`: told for 10 minutes, deleted after a day (at the group's next signal).
- `road_notes`: until they expire (60 to 365 days after the last confirmation) plus 30 days; with the writer's account.
- `ride_certificates`: until the rider withdraws them or deletes the account; a deleted ride's certificate stops working.
- Account deletion: `delete_my_account()` removes the `auth.users` row and cascades remove the rest. Groups led by the rider pass to the next member or go (trigger `profiles_leave_groups`); `cycling_groups.created_by` becomes null.

## Data volume estimate

1 point / 3 s average → 1 200 points/hour → ~150 KB/hour/rider in Postgres. 1 000 riders × 5 h/week ≈ 39 GB/year. Fine for V1; partition `ride_points` by month if it passes ~50 M rows.
