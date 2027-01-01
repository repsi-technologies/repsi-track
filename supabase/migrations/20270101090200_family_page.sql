-- The live page for family (ADR-039): arrival time, phone battery and
-- "reached safely", besides the ride itself.
--
-- The rider's phone works the arrival time out and sends it only while a link
-- that shows it is open. Where they are going is never sent or shown.
-- Everything here is off for links from older apps.

alter table public.rides
  add column battery_pct smallint check (battery_pct between 0 and 100),
  add column charging boolean,
  add column eta_at timestamptz,
  add column reached_safely boolean not null default false;
alter table public.location_shares
  add column show_arrival boolean not null default false;

-- sync_ride's hook: also p_ride.phone {battery, charging, eta} during a ride
-- and p_ride.reached_safely at its end. A key that's missing changes nothing.
create or replace function private.apply_ride_details(p_ride_id uuid, p_uid uuid, p_ride jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  bike uuid;
  pct int;
  eta timestamptz;
begin
  if p_ride ? 'title' then
    update public.rides
       set title = nullif(left(btrim(p_ride->>'title'), 80), '')
     where id = p_ride_id and user_id = p_uid;
  end if;
  if p_ride ? 'bike_id' then
    begin
      bike := nullif(p_ride->>'bike_id', '')::uuid;
    exception when others then
      bike := null;
    end;
    if bike is null or exists (select 1 from public.bikes b where b.id = bike and b.user_id = p_uid) then
      update public.rides set bike_id = bike where id = p_ride_id and user_id = p_uid;
    end if;
  end if;
  if p_ride->>'status' in ('finished','discarded') then
    -- Nobody needs these afterwards.
    update public.rides
       set battery_pct = null, charging = null, eta_at = null,
           reached_safely = reached_safely or coalesce(p_ride->'reached_safely' = 'true'::jsonb, false)
     where id = p_ride_id and user_id = p_uid;
  elsif jsonb_typeof(p_ride->'phone') = 'object' then
    begin
      pct := (p_ride->'phone'->>'battery')::int;
      eta := (p_ride->'phone'->>'eta')::timestamptz;
    exception when others then
      pct := null;
      eta := null;
    end;
    update public.rides
       set battery_pct = case when pct between 0 and 100 then pct end,
           charging = coalesce(p_ride->'phone'->'charging' = 'true'::jsonb, false),
           eta_at = eta
     where id = p_ride_id and user_id = p_uid;
  end if;
end $$;
revoke execute on function private.apply_ride_details(uuid, uuid, jsonb) from public, anon, authenticated;

-- One more switch. Dropped first: two versions would leave calls from older
-- apps without an answer. They still work, with the default.
drop function public.save_share(uuid, text, uuid, int, boolean, boolean, boolean, boolean);
create function public.save_share(
  p_id uuid, p_token_hash text, p_ride_id uuid, p_minutes int,
  p_ends_with_ride boolean, p_show_name boolean, p_show_speed boolean, p_show_route boolean,
  p_show_arrival boolean default false)
returns void language plpgsql security invoker set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if p_token_hash !~ '^[0-9a-f]{64}$' or p_minutes is null or p_minutes not between 1 and 10080 then
    raise exception 'invalid_share' using errcode = '22023';
  end if;
  if p_ride_id is not null and not exists
     (select 1 from public.rides where id = p_ride_id and user_id = uid) then
    raise exception 'ride_not_uploaded' using errcode = 'P0002';
  end if;
  insert into public.location_shares as s
    (id, user_id, ride_id, token_hash, show_name, show_speed, show_route, show_arrival, ends_with_ride, expires_at)
  values (p_id, uid, p_ride_id, decode(p_token_hash, 'hex'), p_show_name, p_show_speed,
          p_show_route, coalesce(p_show_arrival, false), p_ends_with_ride, now() + make_interval(mins => p_minutes))
  on conflict (id) do update set
    ride_id = coalesce(excluded.ride_id, s.ride_id),
    show_name = excluded.show_name, show_speed = excluded.show_speed, show_route = excluded.show_route,
    show_arrival = excluded.show_arrival
  where s.user_id = uid;
end $$;
revoke execute on function public.save_share(uuid, text, uuid, int, boolean, boolean, boolean, boolean, boolean) from public, anon;
grant execute on function public.save_share(uuid, text, uuid, int, boolean, boolean, boolean, boolean, boolean) to authenticated;

-- share_view: battery, charging and eta for links that show them, and 'safe'
-- when the rider said so. Otherwise unchanged from live_share_seen_at.
create or replace function public.share_view(
  p_token_hash text, p_since timestamptz, p_ip_hash text, p_user_agent text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  s public.location_shares;
  r public.rides;
  prof record;
  n_hits int;
  k text;
  lim int;
  max_points constant int := 50000;  -- safety stop, far beyond a day's ride
  started extensions.geography;
  ended extensions.geography;
  latest record;
  since timestamptz := p_since;
  pts jsonb := '[]'::jsonb;
  state text;
  result jsonb;
begin
  if p_token_hash !~ '^[0-9a-f]{64}$' then return null; end if;

  -- 60 looks a minute per viewer, 600 per link.
  foreach k in array array['ip:' || coalesce(p_ip_hash, '?'), 'link:' || p_token_hash] loop
    lim := case when k like 'ip:%' then 60 else 600 end;
    insert into private.share_hits as h (key, window_start, hits)
    values (k, date_trunc('minute', now()), 1)
    on conflict (key) do update
      set hits = case when h.window_start = excluded.window_start then h.hits + 1 else 1 end,
          window_start = excluded.window_start
    returning h.hits into n_hits;
    if n_hits > lim then raise exception 'rate_limited' using errcode = '53400'; end if;
  end loop;
  if random() < 0.005 then
    delete from private.share_hits where window_start < now() - interval '1 hour';
    delete from public.share_access_logs where accessed_at < now() - interval '90 days';
  end if;

  select * into s from public.location_shares
   where token_hash = decode(p_token_hash, 'hex') and revoked_at is null and expires_at > now();
  if not found then return null; end if;
  if p_since is null then
    insert into public.share_access_logs (share_id, ip_hash, user_agent)
    values (s.id, case when p_ip_hash ~ '^[0-9a-f]{64}$' then decode(p_ip_hash, 'hex') end,
            left(p_user_agent, 200));
  end if;

  select split_part(btrim(display_name), ' ', 1) as first_name, privacy_zone_m as zone
    into prof from public.profiles where id = s.user_id;
  result := jsonb_build_object(
    'now', now(), 'cursor', now(),
    'expires_at', case when s.ends_with_ride then null else s.expires_at end,
    'name', case when s.show_name then nullif(prof.first_name, '') end);

  select * into r from public.rides where id = s.ride_id and status <> 'discarded';
  if not found then
    -- "Until the ride ends" and the ride was thrown away: nothing to follow.
    if s.ride_id is not null and s.ends_with_ride then return null; end if;
    return result || jsonb_build_object('state', 'waiting');
  end if;

  state := case r.status when 'recording' then 'live' when 'paused' then 'paused' else 'finished' end;
  if state = 'finished' and s.ends_with_ride then
    -- The link is over. For ten minutes it still says the rider arrived, with
    -- no place attached; then it is gone. If they said they reached safely it
    -- says that for twelve hours: whoever waits for it may look much later.
    if (case when r.reached_safely then coalesce(r.ended_at, r.updated_at) + interval '12 hours'
             else r.updated_at + interval '10 minutes' end) < now() then return null; end if;
    return result || jsonb_build_object('state', 'finished', 'ended_at', r.ended_at, 'safe', r.reached_safely);
  end if;

  select p.geog into started from public.ride_points p
   where p.ride_id = r.id order by p.recorded_at limit 1;
  select p.geog, p.recorded_at, p.speed_mps,
         extensions.st_dwithin(p.geog, started, prof.zone) and prof.zone > 0 as hidden
    into latest from public.ride_points p
   where p.ride_id = r.id order by p.recorded_at desc limit 1;

  -- Privacy zone (docs/04): nothing within it of the start, at any time, and
  -- nothing within it of the end once the ride is over. Then everything is
  -- sent again, because the viewer must drop the last stretch.
  if state = 'finished' then
    ended := latest.geog;
    since := null;
  end if;

  if s.show_route then
    with fresh as (
      select p.recorded_at, p.accuracy_m, p.geog::extensions.geometry as g
        from public.ride_points p
       where p.ride_id = r.id
         -- 10 s overlap: an upload may commit just after a look began.
         and (since is null or p.received_at > since - interval '10 seconds')
         and (prof.zone = 0 or not extensions.st_dwithin(p.geog, started, prof.zone))
         and (prof.zone = 0 or ended is null or not extensions.st_dwithin(p.geog, ended, prof.zone))
       order by p.recorded_at
       limit max_points
    )
    select coalesce(jsonb_agg(jsonb_build_array(
             round(extensions.st_y(g)::numeric, 6), round(extensions.st_x(g)::numeric, 6),
             (extract(epoch from recorded_at) * 1000)::bigint, round(accuracy_m)) order by recorded_at), '[]')
      into pts from fresh;
  elsif state <> 'finished' and latest.geog is not null and not latest.hidden then
    pts := jsonb_build_array(jsonb_build_array(
      round(extensions.st_y(latest.geog::extensions.geometry)::numeric, 6),
      round(extensions.st_x(latest.geog::extensions.geometry)::numeric, 6),
      (extract(epoch from latest.recorded_at) * 1000)::bigint, 0));
  end if;

  return result || jsonb_build_object(
    'state', state,
    'ride', left(md5(r.id::text || s.id::text), 12),
    'started_at', r.started_at, 'ended_at', r.ended_at, 'last_at', latest.recorded_at,
    'seen_at', r.updated_at, 'safe', r.reached_safely,
    'hidden', coalesce(latest.hidden, false) and state <> 'finished',
    'trail', s.show_route, 'full', since is null, 'points', pts)
  || case when s.show_speed then jsonb_build_object(
       'distance_m', round(r.distance_m), 'moving_s', r.moving_time_s,
       'speed_mps', case when state = 'live' then latest.speed_mps end,
       'avg_mps', r.avg_speed_mps)
     else '{}'::jsonb end
  || case when s.show_arrival and state <> 'finished' then jsonb_build_object(
       'battery', r.battery_pct, 'charging', r.charging,
       'eta', case when r.eta_at > now() then r.eta_at end)
     else '{}'::jsonb end;
end $$;
