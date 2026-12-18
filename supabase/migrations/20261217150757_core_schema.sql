-- REPSI TRACK core schema (docs/03-database.md)
create extension if not exists postgis with schema extensions;

-- ---------------------------------------------------------------- helpers
create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- ---------------------------------------------------------------- profiles
create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  display_name text not null check (char_length(display_name) between 2 and 40),
  avatar_path text,
  experience text check (experience in ('beginner','intermediate','professional')),
  bike_type text check (bike_type in ('road','mountain','hybrid','electric','other')),
  weight_kg numeric(5,1) check (weight_kg between 25 and 250),
  discovery_enabled boolean not null default false,
  privacy_zone_m int not null default 300 check (privacy_zone_m between 0 and 1000),
  onboarded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger profiles_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();

-- Every new auth user gets a profile row immediately.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  name text := coalesce(
    nullif(trim(new.raw_user_meta_data->>'display_name'), ''),
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
    'Rider');
begin
  if char_length(name) < 2 then name := 'Rider'; end if;
  insert into public.profiles (id, display_name) values (new.id, left(name, 40))
  on conflict (id) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------- contacts / devices
create table public.emergency_contacts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  phone_e164 text not null check (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  email text,
  created_at timestamptz not null default now()
);
create index emergency_contacts_user_idx on public.emergency_contacts (user_id);

create or replace function public.limit_emergency_contacts()
returns trigger language plpgsql set search_path = '' as $$
begin
  if (select count(*) from public.emergency_contacts where user_id = new.user_id) >= 5 then
    raise exception 'A maximum of 5 emergency contacts is allowed' using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger emergency_contacts_limit before insert on public.emergency_contacts
  for each row execute function public.limit_emergency_contacts();

create table public.devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  platform text not null check (platform in ('android','ios')),
  fcm_token text,
  manufacturer text, model text, os_version text, app_version text,
  last_seen_at timestamptz not null default now(),
  unique (user_id, fcm_token)
);

-- ---------------------------------------------------------------- rides
create table public.rides (
  id uuid primary key,
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  status text not null check (status in ('recording','paused','finished','discarded')),
  started_at timestamptz not null,
  ended_at timestamptz,
  start_point extensions.geography(Point,4326),
  end_point extensions.geography(Point,4326),
  distance_m double precision not null default 0 check (distance_m >= 0),
  moving_time_s int not null default 0 check (moving_time_s >= 0),
  elapsed_time_s int not null default 0 check (elapsed_time_s >= 0),
  avg_speed_mps real, max_speed_mps real,
  elevation_gain_m real, elevation_loss_m real,
  calories_kcal int,
  route extensions.geography(LineString,4326),
  discovery_enabled boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ended_at is null or ended_at >= started_at)
);
create index rides_user_started_idx on public.rides (user_id, started_at desc);
create unique index rides_one_active_per_user on public.rides (user_id)
  where status in ('recording','paused');
create trigger rides_updated_at before update on public.rides
  for each row execute function public.set_updated_at();

create table public.ride_points (
  id uuid primary key,
  ride_id uuid not null references public.rides on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  recorded_at timestamptz not null,
  geog extensions.geography(Point,4326) not null,
  accuracy_m real not null check (accuracy_m >= 0),
  altitude_m real, speed_mps real, heading_deg real,
  source text not null default 'phone' check (source in ('phone','replay','repsi_hw')),
  received_at timestamptz not null default now()
);
create index ride_points_ride_time_idx on public.ride_points (ride_id, recorded_at);
create index ride_points_user_idx on public.ride_points (user_id);

create table public.live_positions (
  user_id uuid primary key references public.profiles on delete cascade,
  ride_id uuid not null references public.rides on delete cascade,
  geog extensions.geography(Point,4326) not null,
  speed_mps real, heading_deg real, accuracy_m real,
  recorded_at timestamptz not null,
  status text not null check (status in ('active','paused')),
  discovery_enabled boolean not null default false,
  recent_track extensions.geography(LineString,4326)
);
create index live_positions_geog_idx on public.live_positions using gist (geog);
create index live_positions_disc_idx on public.live_positions (discovery_enabled, recorded_at);
create index live_positions_ride_idx on public.live_positions (ride_id);

-- ---------------------------------------------------------------- groups
create table public.cycling_groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 40),
  invite_code text not null unique check (invite_code ~ '^[0-9A-HJKMNP-TV-Z]{8}$'),
  leader_id uuid not null references public.profiles,
  origin text not null check (origin in ('manual','discovery')),
  status text not null default 'active' check (status in ('active','closed')),
  accepts_discovery boolean not null default false,
  created_by uuid not null references public.profiles,
  created_at timestamptz not null default now(),
  closed_at timestamptz
);
create index cycling_groups_leader_idx on public.cycling_groups (leader_id);
create index cycling_groups_created_by_idx on public.cycling_groups (created_by);

create table public.group_members (
  group_id uuid not null references public.cycling_groups on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  ride_id uuid references public.rides on delete set null,
  role text not null default 'member' check (role in ('leader','member')),
  status text not null default 'active'
    check (status in ('active','paused','offline','finished','left')),
  joined_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  left_at timestamptz,
  primary key (group_id, user_id)
);
create index group_members_user_idx on public.group_members (user_id) where status <> 'left';
create index group_members_ride_idx on public.group_members (ride_id);

create table public.discovery_suggestions (
  id uuid primary key default gen_random_uuid(),
  target_group_id uuid references public.cycling_groups on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  status text not null default 'open' check (status in ('open','formed','expired'))
);
create index discovery_suggestions_group_idx on public.discovery_suggestions (target_group_id);

create table public.discovery_suggestion_riders (
  suggestion_id uuid not null references public.discovery_suggestions on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  response text not null default 'pending' check (response in ('pending','accepted','declined')),
  responded_at timestamptz,
  primary key (suggestion_id, user_id)
);
create index discovery_suggestion_riders_user_idx on public.discovery_suggestion_riders (user_id);

-- ---------------------------------------------------------------- sharing
create table public.location_shares (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  ride_id uuid references public.rides on delete cascade,
  token_hash bytea not null unique check (octet_length(token_hash) = 32),
  show_name boolean not null default true,
  show_speed boolean not null default false,
  show_route boolean not null default true,
  purpose text not null default 'share' check (purpose in ('share','sos')),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (expires_at > created_at and expires_at <= created_at + interval '7 days')
);
create index location_shares_user_idx on public.location_shares (user_id);
create index location_shares_ride_idx on public.location_shares (ride_id);

create table public.share_access_logs (
  id bigint generated always as identity primary key,
  share_id uuid not null references public.location_shares on delete cascade,
  accessed_at timestamptz not null default now(),
  ip_hash bytea,
  user_agent text
);
create index share_access_logs_share_idx on public.share_access_logs (share_id, accessed_at desc);

-- ---------------------------------------------------------------- safety / moderation
create table public.sos_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  ride_id uuid references public.rides on delete set null,
  geog extensions.geography(Point,4326),
  status text not null check (status in ('sent','cancelled','resolved')),
  share_id uuid references public.location_shares on delete set null,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create index sos_events_user_idx on public.sos_events (user_id, created_at desc);
create index sos_events_ride_idx on public.sos_events (ride_id);
create index sos_events_share_idx on public.sos_events (share_id);

create table public.blocks (
  blocker_id uuid not null default auth.uid() references public.profiles on delete cascade,
  blocked_id uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index blocks_blocked_idx on public.blocks (blocked_id);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references public.profiles on delete cascade,
  reported_id uuid not null references public.profiles on delete cascade,
  group_id uuid references public.cycling_groups on delete set null,
  reason text not null check (char_length(reason) between 3 and 60),
  details text check (char_length(details) <= 2000),
  status text not null default 'open' check (status in ('open','reviewing','closed')),
  created_at timestamptz not null default now(),
  check (reporter_id <> reported_id)
);
create index reports_reporter_idx on public.reports (reporter_id);
create index reports_reported_idx on public.reports (reported_id);
create index reports_group_idx on public.reports (group_id);
