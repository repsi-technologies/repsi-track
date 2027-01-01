-- Journeys and popular routes (ADR-027).
--
-- Popular routes: an anonymous layer of where riders go most, from the
-- finished rides of riders who opt in (profiles.share_popular, off by
-- default; separate from discovery). Each ride's route loses its hidden
-- start and finish (the rider's privacy zone, at least 300 m) before it
-- counts, and a cell shows only when 3 different riders went through it.
-- Nobody can ask whose rides made a cell.
--
-- Journeys: a trip a rider sets out to do (Coimbatore to Chennai), over many
-- rides, alone or with a group. Owner writes; the owner and current members
-- of the journey's group read. journey_progress tells members how far each
-- of them has come along the route, as kilometres only.
--
-- route_cache + route_quota serve the route-plan Edge Function, which asks
-- OpenStreetMap's public router and place search for the app.

-- ------------------------------------------------------------ opt-in
alter table public.profiles
  add column share_popular boolean not null default false;

-- Finished routes in a box, for both features.
create index rides_route_gist on public.rides using gist (route) where status = 'finished';

-- One counter per function and rider, per minute (same table as sync_ride).
create or replace function private.hit(p_fn text, p_limit int)
returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  n int;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  insert into private.rate_hits as r (user_id, fn, window_start, hits)
  values (uid, p_fn, date_trunc('minute', now()), 1)
  on conflict (user_id, fn) do update
    set hits = case when r.window_start = excluded.window_start then r.hits + 1 else 1 end,
        window_start = excluded.window_start
  returning r.hits into n;
  return n <= p_limit;
end $$;
revoke execute on function private.hit(text, int) from public, anon, authenticated;

-- ------------------------------------------------------------ popular routes
-- Cells of about 1/80 of the box (at least ~110 m), for a box of at most
-- 6 × 6 degrees. Returns {cell_deg, cells: [{lat, lng, riders}]}.
create or replace function public.popular_cells(
  p_south double precision, p_west double precision,
  p_north double precision, p_east double precision)
returns jsonb
-- volatile, not stable: the rate counter writes.
language plpgsql security definer set search_path = '' as $$
declare
  span double precision := greatest(p_north - p_south, p_east - p_west);
  cell double precision;
  box extensions.geometry;
  cells jsonb;
begin
  if not private.hit('popular_cells', 20) then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  if p_south is null or p_west is null or p_north is null or p_east is null
     or p_north <= p_south or p_east <= p_west
     or p_south < -90 or p_north > 90 or p_west < -180 or p_east > 180 then
    raise exception 'invalid_box' using errcode = '22023';
  end if;
  if span > 6 then
    raise exception 'box_too_big' using errcode = '22023';
  end if;
  cell := greatest(span / 80, 0.001);
  box := extensions.st_makeenvelope(p_west, p_south, p_east, p_north, 4326);

  with routes as (
    select r.user_id, r.route::extensions.geometry as g,
           extensions.st_length(r.route) as len,
           greatest(pr.privacy_zone_m, 300) as zone
      from public.rides r
      join public.profiles pr on pr.id = r.user_id and pr.share_popular
     where r.status = 'finished' and r.route is not null
       and r.route operator(extensions.&&) box::extensions.geography
  ), trimmed as (
    -- The hidden start and finish never count.
    select user_id,
           extensions.st_linesubstring(g, zone / len, 1 - zone / len) as g
      from routes
     where len > 2 * zone + 50
  ), pts as (
    select t.user_id,
           extensions.st_snaptogrid((d).geom, cell / 2, cell / 2, cell, cell) as c
      from trimmed t,
           lateral extensions.st_dumppoints(
             extensions.st_segmentize(extensions.st_intersection(t.g, box), cell / 2)) d
  ), agg as (
    select c, count(distinct user_id) as riders
      from pts
     group by c
    having count(distinct user_id) >= 3
     order by riders desc
     limit 3000
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'lat', round(extensions.st_y(c)::numeric, 5),
           'lng', round(extensions.st_x(c)::numeric, 5),
           'riders', riders)), '[]'::jsonb)
    into cells
    from agg;
  return jsonb_build_object('cell_deg', cell, 'cells', cells);
end $$;
revoke execute on function public.popular_cells(double precision, double precision, double precision, double precision) from public, anon;
grant execute on function public.popular_cells(double precision, double precision, double precision, double precision) to authenticated;

-- ------------------------------------------------------------ journeys
create table public.journeys (
  id uuid primary key,
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  group_id uuid references public.cycling_groups on delete set null,
  name text not null check (char_length(name) between 1 and 60),
  from_label text not null check (char_length(from_label) <= 200),
  from_lat double precision not null check (from_lat between -90 and 90),
  from_lng double precision not null check (from_lng between -180 and 180),
  to_label text not null check (char_length(to_label) <= 200),
  to_lat double precision not null check (to_lat between -90 and 90),
  to_lng double precision not null check (to_lng between -180 and 180),
  route_coords jsonb not null check (
    jsonb_typeof(route_coords) = 'array'
    and jsonb_array_length(route_coords) between 2 and 20000),
  route extensions.geography(LineString, 4326),     -- filled from route_coords
  distance_m double precision not null check (distance_m between 0 and 5000000),
  starts_on date not null,
  finish_by date not null,
  status text not null default 'active' check (status in ('active','ended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (finish_by >= starts_on)
);
create index journeys_user_idx on public.journeys (user_id);
create index journeys_group_idx on public.journeys (group_id) where group_id is not null;
create trigger journeys_updated_at before update on public.journeys
  for each row execute function public.set_updated_at();

create or replace function private.journey_route()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.route := (
    select extensions.st_setsrid(extensions.st_makeline(
             extensions.st_makepoint((c->>0)::float8, (c->>1)::float8) order by o), 4326)::extensions.geography
      from jsonb_array_elements(new.route_coords) with ordinality as e(c, o));
  return new;
end $$;
revoke execute on function private.journey_route() from public, anon, authenticated;
create trigger journeys_route before insert or update of route_coords on public.journeys
  for each row execute function private.journey_route();

-- 20 active journeys per rider.
create or replace function private.limit_journeys()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.journeys where user_id = new.user_id and status = 'active') >= 20 then
    raise exception 'too_many_journeys' using errcode = '23514';
  end if;
  return new;
end $$;
revoke execute on function private.limit_journeys() from public, anon, authenticated;
create trigger journeys_limit before insert on public.journeys
  for each row execute function private.limit_journeys();

alter table public.journeys enable row level security;
create policy journeys_select on public.journeys for select to authenticated
  using (user_id = (select auth.uid())
         or (group_id is not null and private.is_group_member(group_id)));
-- Only into a group the rider is in.
create policy journeys_insert_self on public.journeys for insert to authenticated
  with check (user_id = (select auth.uid())
              and (group_id is null or private.is_group_member(group_id)));
create policy journeys_update_self on public.journeys for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid())
              and (group_id is null or private.is_group_member(group_id)));
create policy journeys_delete_self on public.journeys for delete to authenticated
  using (user_id = (select auth.uid()));
revoke all on public.journeys from anon;
grant select, insert, update, delete on public.journeys to authenticated;

-- How far each rider has come: finished rides from the first day on whose
-- route mostly runs within 3 km of the journey. For a group journey: the
-- owner and the group's current members; else the owner alone. Null for
-- anyone who may not see the journey. Kilometres only, never places.
create or replace function public.journey_progress(p_journey_id uuid)
returns table (user_id uuid, name text, ridden_m double precision, is_me boolean)
language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  j public.journeys;
  v_me uuid := auth.uid();
begin
  if not private.hit('journey_progress', 30) then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  select * into j from public.journeys where id = p_journey_id and status = 'active';
  if j.id is null
     or not (j.user_id = v_me or (j.group_id is not null and private.is_group_member(j.group_id))) then
    return;
  end if;
  return query
  with riders as (
    select j.user_id as uid
    union
    select m.user_id from public.group_members m
     where j.group_id is not null and m.group_id = j.group_id and m.status <> 'left'
  ), ridden as (
    select r.user_id,
           sum(r.distance_m) as m
      from public.rides r
      join riders x on x.uid = r.user_id
     where r.status = 'finished' and r.route is not null
       and r.started_at >= j.starts_on::timestamptz - interval '14 hours'  -- any time zone's day
       and r.route operator(extensions.&&) extensions.st_expand(j.route::extensions.geometry, 0.03)::extensions.geography
       and extensions.st_length(extensions.st_intersection(
             r.route::extensions.geometry,
             extensions.st_buffer(j.route, 3000)::extensions.geometry)::extensions.geography)
           >= 0.5 * extensions.st_length(r.route)
     group by r.user_id
  )
  select x.uid,
         split_part(coalesce(p.display_name, 'Rider'), ' ', 1),
         least(coalesce(d.m, 0), j.distance_m),
         x.uid = v_me
    from riders x
    join public.profiles p on p.id = x.uid
    left join ridden d on d.user_id = x.uid;
end $$;
revoke execute on function public.journey_progress(uuid) from public, anon;
grant execute on function public.journey_progress(uuid) to authenticated;

-- ------------------------------------------------------------ route planner
-- Answers of OpenStreetMap's public router and place search, kept 30 days
-- (their policies ask for caching). Only the Edge Function (service role)
-- reads or writes it.
create table public.route_cache (
  key text primary key,
  body jsonb not null,
  created_at timestamptz not null default now()
);
alter table public.route_cache enable row level security;
revoke all on public.route_cache from public, anon, authenticated;

-- Called by the Edge Function with the rider's own token: proves a signed-in
-- rider asks, and keeps each rider to 10 planner calls a minute.
create or replace function public.route_quota()
returns boolean
language sql security definer set search_path = '' as $$
  select private.hit('route_plan', 10);
$$;
revoke execute on function public.route_quota() from public, anon;
grant execute on function public.route_quota() to authenticated;
