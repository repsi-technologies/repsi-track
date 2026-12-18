-- Opt-in auto-join (ADR-015, docs/05 → Auto-join).
--
-- Off by default for riders and for groups. Only discoverable riders, and
-- groups open to discovery, can turn it on. V1 matches on the ride_points the
-- app already uploads every ~30 s while recording; Stage 8 moves the same rules
-- onto live_positions / discovery-tick.

alter table public.profiles
  add column auto_join_nearby boolean not null default false,
  add constraint profiles_auto_join_needs_discovery
    check (not auto_join_nearby or discovery_enabled);

alter table public.cycling_groups
  add column accepts_auto_join boolean not null default false,
  add constraint cycling_groups_auto_join_needs_discovery
    check (not accepts_auto_join or accepts_discovery);

alter table public.group_members
  add column joined_via text not null default 'invite'
    check (joined_via in ('invite','auto')),
  -- false while a rider who was added by someone else's auto-join
  -- has not been told yet; auto_join_nearby() tells them once.
  add column announced boolean not null default true;

comment on column public.profiles.auto_join_nearby is
  'Rider agreed to be added, without a prompt, to a nearby group riding the same route (ADR-015). Requires discovery_enabled.';
comment on column public.cycling_groups.accepts_auto_join is
  'Leader lets opted-in riders on the same route join without a prompt (ADR-015). Requires accepts_discovery.';

-- Recent stretch of one ride, from uploaded points.
create or replace function private.ride_recent(p_ride_id uuid, p_since timestamptz)
returns table (n int, first_at timestamptz, last_at timestamptz,
               first_geog extensions.geography, last_geog extensions.geography,
               line extensions.geography)
language sql stable set search_path = '' as $$
  select count(*)::int, min(recorded_at), max(recorded_at),
         (array_agg(geog order by recorded_at))[1],
         (array_agg(geog order by recorded_at desc))[1],
         case when count(*) >= 2 then
           extensions.st_makeline(geog::extensions.geometry order by recorded_at)::extensions.geography
         end
  from public.ride_points
  where ride_id = p_ride_id and recorded_at >= p_since;
$$;
revoke all on function private.ride_recent(uuid, timestamptz) from public, anon, authenticated;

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
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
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
  if my_ride.start_point is not null
     and extensions.st_dwithin(me.last_geog, my_ride.start_point, my_zone) then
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
     where r.status = 'recording' and r.user_id <> uid
       and t.n >= 3 and t.last_at >= now() - fresh
       and extensions.st_dwithin(t.last_geog, me.last_geog, near_m)
       and extensions.st_length(t.line)
             / greatest(extract(epoch from t.last_at - t.first_at), 1) >= min_speed_mps
       -- consent: their group lets riders auto-join, or they opted in themselves
       and (grp.accepts_auto_join or (grp.id is null and p.auto_join_nearby))
       -- outside their hidden start zone
       and (r.start_point is null
            or not extensions.st_dwithin(t.last_geog, r.start_point, p.privacy_zone_m))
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
     order by extensions.st_distance(t.last_geog, me.last_geog)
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
