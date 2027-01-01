-- Riders name their own rides (ADR-025). The app no longer makes up names
-- like "Morning ride": a ride has no name until the rider gives it one.
--
-- rides.title holds it. sync_ride takes it from p_ride.title, through the
-- small private.apply_ride_details hook, so later details (the bike) only
-- replace that hook and not the whole upload function. my_ride_history
-- returns it. A ride only the server has is renamed with a plain update,
-- which rides_all_self already allows its owner.

alter table public.rides
  add column title text check (title is null or char_length(title) between 1 and 80);

-- Keys missing from p_ride leave the column as it is, so an older app that
-- doesn't know about names never wipes one set on another phone.
create or replace function private.apply_ride_details(p_ride_id uuid, p_uid uuid, p_ride jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p_ride ? 'title' then
    update public.rides
       set title = nullif(left(btrim(p_ride->>'title'), 80), '')
     where id = p_ride_id and user_id = p_uid;
  end if;
end $$;
revoke execute on function private.apply_ride_details(uuid, uuid, jsonb) from public, anon, authenticated;

create or replace function public.sync_ride(p_ride jsonb, p_points jsonb default '[]'::jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  rid uuid;
  new_status text := p_ride->>'status';
  owner uuid;
  cur_status text;
  hits int;
  acked uuid[] := '{}';
  rejected uuid[] := '{}';
  s jsonb := coalesce(p_ride->'summary', '{}'::jsonb);
  followed boolean;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  begin
    rid := (p_ride->>'id')::uuid;
  exception when others then
    raise exception 'invalid_ride' using errcode = '22023', detail = 'ride.id must be a uuid';
  end;
  if rid is null or new_status is null
     or new_status not in ('recording','paused','finished','discarded')
     or p_ride->>'started_at' is null then
    raise exception 'invalid_ride' using errcode = '22023';
  end if;
  if jsonb_typeof(coalesce(p_points, '[]'::jsonb)) <> 'array'
     or jsonb_array_length(coalesce(p_points, '[]'::jsonb)) > 1000 then
    raise exception 'too_many_points' using errcode = '22023', detail = 'at most 1000 points per call';
  end if;

  -- 30 calls per minute per user
  insert into private.rate_hits as r (user_id, fn, window_start, hits)
  values (uid, 'sync_ride', date_trunc('minute', now()), 1)
  on conflict (user_id, fn) do update
    set hits = case when r.window_start = excluded.window_start then r.hits + 1 else 1 end,
        window_start = excluded.window_start
  returning r.hits into hits;
  if hits > 30 then
    raise exception 'rate_limited' using errcode = '53400';
  end if;

  select user_id, status into owner, cur_status from public.rides where id = rid for update;
  if owner is not null and owner <> uid then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  -- A discarded ride stays discarded; its points are gone. Ack so the
  -- client can purge its copy.
  if cur_status = 'discarded' then
    select coalesce(array_agg((p->>'id')::uuid), '{}') into acked
      from jsonb_array_elements(coalesce(p_points, '[]'::jsonb)) p;
    return jsonb_build_object('acked', to_jsonb(acked), 'rejected', '[]'::jsonb);
  end if;
  -- Never move a finished ride back to recording/paused (late retry).
  if cur_status = 'finished' and new_status in ('recording','paused') then
    new_status := 'finished';
  end if;

  -- Only one active ride per user: an older active ride on the server is
  -- stale (lost phone, reinstall). Close it at its last point.
  if new_status in ('recording','paused') then
    update public.rides r
       set status = 'finished',
           ended_at = greatest(r.started_at, coalesce(
             (select max(recorded_at) from public.ride_points where ride_id = r.id), r.started_at))
     where r.user_id = uid and r.status in ('recording','paused') and r.id <> rid;
  end if;

  insert into public.rides as r (
    id, user_id, status, started_at, ended_at, discovery_enabled,
    distance_m, moving_time_s, elapsed_time_s, avg_speed_mps, max_speed_mps,
    elevation_gain_m, elevation_loss_m, calories_kcal)
  values (
    rid, uid, new_status, (p_ride->>'started_at')::timestamptz,
    (p_ride->>'ended_at')::timestamptz,
    coalesce((p_ride->>'discovery_enabled')::boolean, false),
    greatest(coalesce((s->>'distance_m')::float8, 0), 0),
    greatest(coalesce((s->>'moving_time_s')::int, 0), 0),
    greatest(coalesce((s->>'elapsed_time_s')::int, 0), 0),
    (s->>'avg_speed_mps')::real, (s->>'max_speed_mps')::real,
    (s->>'elevation_gain_m')::real, (s->>'elevation_loss_m')::real,
    (s->>'calories_kcal')::int)
  on conflict (id) do update set
    status = excluded.status,
    ended_at = excluded.ended_at,
    discovery_enabled = excluded.discovery_enabled,
    distance_m = case when s ? 'distance_m' then excluded.distance_m else r.distance_m end,
    moving_time_s = case when s ? 'moving_time_s' then excluded.moving_time_s else r.moving_time_s end,
    elapsed_time_s = case when s ? 'elapsed_time_s' then excluded.elapsed_time_s else r.elapsed_time_s end,
    avg_speed_mps = coalesce(excluded.avg_speed_mps, r.avg_speed_mps),
    max_speed_mps = coalesce(excluded.max_speed_mps, r.max_speed_mps),
    elevation_gain_m = coalesce(excluded.elevation_gain_m, r.elevation_gain_m),
    elevation_loss_m = coalesce(excluded.elevation_loss_m, r.elevation_loss_m),
    calories_kcal = coalesce(excluded.calories_kcal, r.calories_kcal);

  -- What the rider says about the ride (its name; later its bike).
  perform private.apply_ride_details(rid, uid, p_ride);

  if new_status = 'discarded' then
    -- The rider deleted this ride: drop its track from the server too.
    delete from public.ride_points where ride_id = rid;
    update public.rides set route = null, start_point = null, end_point = null where id = rid;
    begin
      perform private.publish_live(rid);
    exception when others then
      raise warning 'publish_live: %', sqlerrm;
    end;
    select coalesce(array_agg((p->>'id')::uuid), '{}') into acked
      from jsonb_array_elements(coalesce(p_points, '[]'::jsonb)) p;
    return jsonb_build_object('acked', to_jsonb(acked), 'rejected', '[]'::jsonb);
  end if;

  -- Points: valid ones are stored (or were already); invalid ones are
  -- rejected for good so the client stops retrying them.
  with pts as (
    select p->>'id' as id_txt, p
      from jsonb_array_elements(coalesce(p_points, '[]'::jsonb)) p
  ), parsed as (
    select id_txt,
           case when id_txt ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                then id_txt::uuid end as id,
           (p->>'t')::timestamptz as t,
           (p->>'lat')::float8 as lat, (p->>'lng')::float8 as lng,
           (p->>'acc')::real as acc, (p->>'alt')::real as alt,
           (p->>'spd')::real as spd, (p->>'hdg')::real as hdg,
           coalesce(p->>'src', 'phone') as src
      from pts
  ), valid as (
    select * from parsed
     where id is not null and t is not null
       and t <= now() + interval '5 minutes'
       and lat between -90 and 90 and lng between -180 and 180
       and acc >= 0 and src in ('phone','replay','repsi_hw')
  ), ins as (
    insert into public.ride_points
      (id, ride_id, user_id, recorded_at, geog, accuracy_m, altitude_m, speed_mps, heading_deg, source)
    select id, rid, uid, t,
           extensions.st_setsrid(extensions.st_makepoint(lng, lat), 4326)::extensions.geography,
           acc, alt, case when spd >= 0 then spd end, hdg, src
      from valid
    on conflict (id) do nothing
    returning id
  )
  select coalesce((select array_agg(id) from valid), '{}'),
         coalesce((select array_agg(id) from parsed where id is not null
                    and id not in (select id from valid)), '{}')
    into acked, rejected;

  -- A finished ride gets its route line and endpoints from the stored points.
  if new_status = 'finished' then
    update public.rides r set
      route = (select case when count(*) >= 2 then
                 extensions.st_makeline(geog::extensions.geometry order by recorded_at)::extensions.geography end
               from public.ride_points where ride_id = rid),
      start_point = (select geog from public.ride_points where ride_id = rid order by recorded_at limit 1),
      end_point = (select geog from public.ride_points where ride_id = rid order by recorded_at desc limit 1)
    where r.id = rid;
  end if;

  -- The group map. A problem there must never fail an upload.
  begin
    followed := private.publish_live(rid);
  exception when others then
    raise warning 'publish_live: %', sqlerrm;
  end;

  return jsonb_build_object('acked', to_jsonb(acked), 'rejected', to_jsonb(rejected),
                            'followed', followed);
end $$;

revoke execute on function public.sync_ride(jsonb, jsonb) from public, anon;
grant execute on function public.sync_ride(jsonb, jsonb) to authenticated;

-- The return type changes, so the function is made anew.
drop function public.my_ride_history(int);
create function public.my_ride_history(p_limit int default 100)
returns table (
  id uuid,
  title text,
  started_at timestamptz,
  ended_at timestamptz,
  distance_m double precision,
  moving_time_s int,
  elapsed_time_s int,
  avg_speed_mps real,
  max_speed_mps real,
  elevation_gain_m real,
  elevation_loss_m real,
  calories_kcal int,
  route_geojson text
)
language sql stable security invoker set search_path = '' as $$
  select r.id, r.title, r.started_at, r.ended_at, r.distance_m, r.moving_time_s,
         r.elapsed_time_s, r.avg_speed_mps, r.max_speed_mps,
         r.elevation_gain_m, r.elevation_loss_m, r.calories_kcal,
         extensions.st_asgeojson(
           extensions.st_simplify(r.route::extensions.geometry, 0.00003), 6)
    from public.rides r
   where r.user_id = (select auth.uid()) and r.status = 'finished'
   order by r.started_at desc
   limit least(greatest(p_limit, 1), 500);
$$;
revoke execute on function public.my_ride_history(int) from public, anon;
grant execute on function public.my_ride_history(int) to authenticated;
