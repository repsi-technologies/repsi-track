-- auto_join_nearby: enforce the hidden start zone during the ride. sync_ride
-- only sets rides.start_point when a ride finishes, so it is null while
-- recording and the zone check was skipped for both riders (found on the
-- emulator). Use the first uploaded point until start_point exists.
-- Otherwise unchanged from 20261218102535.

-- Called by the app about every 30 s while recording. Returns the group the
-- caller is now riding with when that just happened (by their own match, or
-- because another opted-in rider's match added them); otherwise no row.
create or replace function public.auto_join_nearby(p_ride_id uuid)
returns table (group_id uuid, group_name text)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  near_m constant double precision := 300;      -- docs/05 discovery defaults
  same_route_m constant double precision := 50;
  max_heading_deg constant double precision := 30;
  min_speed_mps constant double precision := 2;
  fresh constant interval := interval '90 seconds';   -- 30 s sync + slack
  my_ride public.rides;
  my_name text;
  my_zone int;
  me record;      -- my last 2 min
  me3 record;     -- my last 3 min (the line others are compared against)
  my_bearing double precision;
  c record;
  d_mine double precision;
  d_theirs double precision;
  gid uuid;
  gname text;
  n_hits int;
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  -- 10 calls per minute per rider (the app makes 2); keeps the shared lock free.
  insert into private.rate_hits as rh (user_id, fn, window_start, hits)
  values (uid, 'auto_join_nearby', date_trunc('minute', now()), 1)
  on conflict (user_id, fn) do update
    set hits = case when rh.window_start = excluded.window_start then rh.hits + 1 else 1 end,
        window_start = excluded.window_start
  returning rh.hits into n_hits;
  if n_hits > 10 then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  -- One matcher at a time, so two riders can't put each other in two groups.
  perform pg_advisory_xact_lock(hashtext('public.auto_join_nearby'));

  -- 1. Another rider's match added me: tell me once.
  select g.id, g.name into gid, gname
    from public.group_members m join public.cycling_groups g on g.id = m.group_id
   where m.user_id = uid and not m.announced and g.status = 'active'
     and m.status in ('active','paused','offline')
   order by m.joined_at desc limit 1;
  if gid is not null then
    update public.group_members gm set announced = true
     where gm.group_id = gid and gm.user_id = uid;
    return query select gid, gname;
    return;
  end if;

  -- 2. Only riders who opted in, on their own recording ride.
  select p.display_name, p.privacy_zone_m into my_name, my_zone
    from public.profiles p where p.id = uid and p.auto_join_nearby and p.discovery_enabled;
  if not found then return; end if;
  select * into my_ride from public.rides r
   where r.id = p_ride_id and r.user_id = uid and r.status = 'recording';
  if not found then return; end if;
  -- FR-24: discovery is also switched per ride ("Find riders heading my way").
  if not my_ride.discovery_enabled then return; end if;

  -- Already riding with a group, or left one during this ride: leave them be.
  if exists (select 1 from public.group_members m
               join public.cycling_groups g on g.id = m.group_id
              where m.user_id = uid
                and ((m.status in ('active','paused','offline') and g.status = 'active')
                     or m.left_at >= my_ride.started_at)) then
    return;
  end if;

  select * into me from private.ride_recent(p_ride_id, now() - interval '2 minutes');
  if me.n < 3 or me.last_at < now() - fresh
     or me.last_at - me.first_at < interval '30 seconds' then
    return;
  end if;
  -- Still inside my hidden start zone, or not moving: not discoverable yet.
  -- rides.start_point is only filled when the ride finishes (sync_ride), so
  -- while recording the start is the first uploaded point.
  if extensions.st_dwithin(me.last_geog,
       coalesce(my_ride.start_point,
                (select rp.geog from public.ride_points rp
                  where rp.ride_id = p_ride_id order by rp.recorded_at limit 1)),
       my_zone) then
    return;
  end if;
  if extensions.st_length(me.line)
       / greatest(extract(epoch from me.last_at - me.first_at), 1) < min_speed_mps then
    return;
  end if;
  my_bearing := degrees(extensions.st_azimuth(me.first_geog, me.last_geog));
  select * into me3 from private.ride_recent(p_ride_id, now() - interval '3 minutes');

  for c in
    select r.id as ride_id, r.user_id, p.display_name,
           t.first_geog, t.last_geog, t.line,
           grp.id as grp_id, grp.name as grp_name
      from public.rides r
      join public.profiles p on p.id = r.user_id and p.discovery_enabled
      cross join lateral private.ride_recent(r.id, now() - interval '3 minutes') t
      left join lateral (
        select g.id, g.name, g.accepts_auto_join
          from public.group_members m join public.cycling_groups g on g.id = m.group_id
         where m.user_id = r.user_id and m.status in ('active','paused','offline')
           and g.status = 'active'
         order by m.joined_at desc limit 1) grp on true
     where r.status = 'recording' and r.user_id <> uid and r.discovery_enabled
       and t.n >= 3 and t.last_at >= now() - fresh
       and extensions.st_dwithin(t.last_geog, me.last_geog, near_m)
       and extensions.st_length(t.line)
             / greatest(extract(epoch from t.last_at - t.first_at), 1) >= min_speed_mps
       -- consent: their group lets riders auto-join, or they opted in themselves
       and (grp.accepts_auto_join or (grp.id is null and p.auto_join_nearby))
       -- outside their hidden start zone (first uploaded point while recording)
       and not extensions.st_dwithin(t.last_geog,
             coalesce(r.start_point,
                      (select rp.geog from public.ride_points rp
                        where rp.ride_id = r.id order by rp.recorded_at limit 1)),
             p.privacy_zone_m)
       -- a rider who left a group this ride is not pulled into a new one
       and (grp.id is not null or not exists (
             select 1 from public.group_members x
              where x.user_id = r.user_id and x.left_at >= r.started_at))
       -- never back into a group I was in before
       and (grp.id is null or not exists (
             select 1 from public.group_members x
              where x.group_id = grp.id and x.user_id = uid))
       -- blocks, either way, with the rider or anyone in their group
       and not exists (
             select 1 from public.blocks b
              where (b.blocker_id = uid and b.blocked_id = r.user_id)
                 or (b.blocker_id = r.user_id and b.blocked_id = uid))
       and (grp.id is null or not exists (
             select 1 from public.group_members x join public.blocks b
                 on (b.blocker_id = x.user_id and b.blocked_id = uid)
                 or (b.blocker_id = uid and b.blocked_id = x.user_id)
              where x.group_id = grp.id and x.status <> 'left'))
     -- a group already riding here beats starting a second one (docs/05)
     order by (grp.id is null), extensions.st_distance(t.last_geog, me.last_geog)
  loop
    -- same direction
    if coalesce(abs(mod((degrees(extensions.st_azimuth(c.first_geog, c.last_geog))
                         - my_bearing + 540)::numeric, 360) - 180), 180) > max_heading_deg then
      continue;
    end if;
    -- same road: the trailing rider's recent points all lie on the leader's track
    select max(extensions.st_distance(rp.geog, c.line)) into d_mine
      from public.ride_points rp
     where rp.ride_id = p_ride_id and rp.recorded_at >= now() - interval '2 minutes';
    select max(extensions.st_distance(rp.geog, me3.line)) into d_theirs
      from public.ride_points rp
     where rp.ride_id = c.ride_id and rp.recorded_at >= now() - interval '2 minutes';
    if least(d_mine, d_theirs) > same_route_m then continue; end if;

    if c.grp_id is not null then
      insert into public.group_members (group_id, user_id, ride_id, joined_via)
      values (c.grp_id, uid, p_ride_id, 'auto');
      return query select c.grp_id, c.grp_name;
      return;
    end if;

    gname := left(split_part(trim(c.display_name), ' ', 1) || ' & '
                  || split_part(trim(my_name), ' ', 1) || ' ride', 40);
    insert into public.cycling_groups
      (name, invite_code, leader_id, origin, accepts_discovery, accepts_auto_join, created_by)
    values (gname, public.new_invite_code(), c.user_id, 'discovery', true, true, uid)
    returning id into gid;
    insert into public.group_members (group_id, user_id, ride_id, role, joined_via, announced)
    values (gid, c.user_id, c.ride_id, 'leader', 'auto', false),
           (gid, uid, p_ride_id, 'member', 'auto', true);
    return query select gid, gname;
    return;
  end loop;
end $$;

revoke execute on function public.auto_join_nearby(uuid) from public, anon;
grant execute on function public.auto_join_nearby(uuid) to authenticated;
