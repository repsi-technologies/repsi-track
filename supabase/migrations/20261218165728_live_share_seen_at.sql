-- share_view: add 'seen_at', the last time the phone was in touch. A rider at
-- a red light sends no new points, so the last point alone looked like a lost
-- signal. Otherwise unchanged from live_share.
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
    -- no place attached; then it is gone.
    if r.updated_at < now() - interval '10 minutes' then return null; end if;
    return result || jsonb_build_object('state', 'finished', 'ended_at', r.ended_at);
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
    'seen_at', r.updated_at,
    'hidden', coalesce(latest.hidden, false) and state <> 'finished',
    'trail', s.show_route, 'full', since is null, 'points', pts)
  || case when s.show_speed then jsonb_build_object(
       'distance_m', round(r.distance_m), 'moving_s', r.moving_time_s,
       'speed_mps', case when state = 'live' then latest.speed_mps end,
       'avg_mps', r.avg_speed_mps)
     else '{}'::jsonb end;
end $$;
