-- Group members see each other live (docs/05 → Live group map, ADR-021).
--
-- There is no second stream: the points a ride uploads anyway (sync_ride) also
-- move its rider on the group map. sync_ride calls private.publish_live, which
-- keeps one row per rider in live_positions and broadcasts it on the group's
-- private Realtime channel. Phones can only listen on that channel.

-- ------------------------------------------------------------ tables
-- Inside the hidden start zone the place is never stored here, because group
-- members may read this table: geog is null and hidden is true.
alter table public.live_positions
  alter column geog drop not null,
  alter column recorded_at drop not null,       -- no GPS fix yet
  add column hidden boolean not null default false,
  add column seen_at timestamptz not null default now();  -- last contact with the phone

-- Part of the channel's name. Realtime checks membership only when someone
-- joins a channel, so a rider who leaves could go on listening. A new name
-- each time somebody leaves ends that.
alter table public.cycling_groups
  add column live_epoch int not null default 0;

-- Who has a group's map open. Phones upload more often while someone looks.
create table private.group_looks (
  group_id uuid not null references public.cycling_groups on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  looked_at timestamptz not null,
  primary key (group_id, user_id)
);
create index group_looks_user_idx on private.group_looks (user_id);
alter table private.group_looks enable row level security;
revoke all on private.group_looks from public, anon, authenticated;

-- Last known place of a silent rider: two hours for group members, then gone.
drop policy live_positions_select on public.live_positions;
create policy live_positions_select on public.live_positions for select to authenticated
  using (user_id = (select auth.uid())
         or (seen_at > now() - interval '2 hours' and private.shares_active_group_with(user_id)));

-- ------------------------------------------------------------ the channel
create function private.group_topic(p_group_id uuid, p_epoch int)
returns text language sql immutable set search_path = '' as $$
  select 'group:' || p_group_id || ':' || p_epoch;
$$;

create function private.can_hear(p_topic text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.group_members m join public.cycling_groups g on g.id = m.group_id
     where m.user_id = (select auth.uid()) and m.status <> 'left' and g.status = 'active'
       and p_topic = private.group_topic(g.id, g.live_epoch));
$$;

-- Listening only. Without an insert policy no phone can send on any channel,
-- so nobody can place another rider on the map.
create policy group_members_listen on realtime.messages for select to authenticated
  using (extension = 'broadcast' and private.can_hear((select realtime.topic())));

create function private.tell_group(p_group_id uuid, p_event text, p_payload jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare topic text;
begin
  select private.group_topic(id, live_epoch) into topic
    from public.cycling_groups where id = p_group_id and status = 'active';
  if topic is not null then
    perform realtime.send(p_payload, p_event, topic, true);
  end if;
end $$;

-- Joined, left or finished: the others load the list again.
create function private.group_member_changed()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  gid uuid := case when tg_op = 'DELETE' then old.group_id else new.group_id end;
  uid uuid := case when tg_op = 'DELETE' then old.user_id else new.user_id end;
  st text := case when tg_op = 'DELETE' then 'left' else new.status end;
begin
  perform private.tell_group(gid, 'member', jsonb_build_object('user_id', uid, 'status', st));
  if st = 'left' then
    update public.cycling_groups set live_epoch = live_epoch + 1 where id = gid;
  end if;
  return null;
end $$;
create trigger group_members_joined after insert on public.group_members
  for each row execute function private.group_member_changed();
create trigger group_members_gone after delete on public.group_members
  for each row when (old.status <> 'left') execute function private.group_member_changed();
create trigger group_members_changed after update of status on public.group_members
  for each row when (old.status is distinct from new.status
                     and (new.status in ('left', 'finished') or old.status = 'left'))
  execute function private.group_member_changed();

-- ------------------------------------------------------------ what others see
-- One rider as group members may see them; also the body of a 'pos' message.
create function private.live_json(l public.live_positions)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'user_id', l.user_id, 'status', l.status, 'hidden', l.hidden,
    'seen', l.seen_at, 't', l.recorded_at, 'now', now())
  || case when l.geog is null or l.seen_at < now() - interval '2 hours' then '{}'::jsonb
     else jsonb_build_object(
       'lat', round(extensions.st_y(l.geog::extensions.geometry)::numeric, 6),
       'lng', round(extensions.st_x(l.geog::extensions.geometry)::numeric, 6),
       'spd', l.speed_mps, 'hdg', l.heading_deg, 'acc', l.accuracy_m) end;
$$;

-- Puts the ride's newest point on the maps of its rider's groups. Returns
-- whether anyone is there to see it: another member riding, or looking at the
-- map. The app then uploads every few seconds instead of every 30. Null means
-- there is no other member, so the app has nobody to stay in touch with.
create function private.publish_live(p_ride_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  r public.rides;
  zone int;
  started extensions.geography;
  latest record;
  is_hidden boolean;
  l public.live_positions;
  g record;
begin
  select * into r from public.rides where id = p_ride_id;
  if not found then return null; end if;

  -- Over: the place goes at once, so nobody is left pointing at a front door.
  if r.status not in ('recording', 'paused') then
    delete from public.live_positions where ride_id = r.id;
    update public.group_members set status = 'finished', last_seen_at = now()
     where user_id = r.user_id and ride_id = r.id and status not in ('finished', 'left');
    return null;
  end if;

  if not exists (select 1 from public.group_members m join public.cycling_groups c on c.id = m.group_id
                  where m.user_id = r.user_id and m.status <> 'left' and c.status = 'active') then
    delete from public.live_positions where user_id = r.user_id;
    return null;
  end if;

  -- The same rule as share links: nothing within the privacy zone of the
  -- start, which while riding is the first uploaded point.
  select privacy_zone_m into zone from public.profiles where id = r.user_id;
  select p.geog into started from public.ride_points p
   where p.ride_id = r.id order by p.recorded_at limit 1;
  select p.geog, p.recorded_at, p.speed_mps, p.heading_deg, p.accuracy_m into latest
    from public.ride_points p where p.ride_id = r.id order by p.recorded_at desc limit 1;
  is_hidden := zone > 0 and coalesce(extensions.st_dwithin(latest.geog, started, zone), false);

  insert into public.live_positions as x
    (user_id, ride_id, geog, speed_mps, heading_deg, accuracy_m, recorded_at, status,
     discovery_enabled, hidden, seen_at)
  values (
    r.user_id, r.id, case when not is_hidden then latest.geog end,
    case when not is_hidden then latest.speed_mps end,
    case when not is_hidden then latest.heading_deg end,
    case when not is_hidden then latest.accuracy_m end,
    latest.recorded_at, case r.status when 'paused' then 'paused' else 'active' end,
    r.discovery_enabled, is_hidden, now())
  on conflict (user_id) do update set
    ride_id = excluded.ride_id, geog = excluded.geog, speed_mps = excluded.speed_mps,
    heading_deg = excluded.heading_deg, accuracy_m = excluded.accuracy_m,
    recorded_at = excluded.recorded_at, status = excluded.status,
    discovery_enabled = excluded.discovery_enabled, hidden = excluded.hidden,
    seen_at = excluded.seen_at
  returning x.* into l;

  update public.group_members m
     set status = l.status, last_seen_at = now(), ride_id = r.id
    from public.cycling_groups c
   where c.id = m.group_id and c.status = 'active' and m.user_id = r.user_id and m.status <> 'left';

  for g in select m.group_id from public.group_members m
            where m.user_id = r.user_id and m.status <> 'left' loop
    perform private.tell_group(g.group_id, 'pos',
      private.live_json(l) || jsonb_build_object('dist', round(r.distance_m)));
  end loop;

  return (
    select bool_or(
        exists (select 1 from public.live_positions x
                 where x.user_id = o.user_id and x.status = 'active'
                   and x.seen_at > now() - interval '2 minutes')
        or exists (select 1 from private.group_looks w
                    where w.group_id = me.group_id and w.user_id = o.user_id
                      and w.looked_at > now() - interval '75 seconds'))
      from public.group_members me
      join public.cycling_groups c on c.id = me.group_id and c.status = 'active'
      join public.group_members o on o.group_id = me.group_id
                                 and o.user_id <> me.user_id and o.status <> 'left'
     where me.user_id = r.user_id and me.status <> 'left');
end $$;

-- Everyone in the group and where they are now, for members only (null for
-- anyone else). 'topic' is the channel to listen on until the next answer.
create function public.group_live(p_group_id uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  topic text;
  n_hits int;
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  insert into private.rate_hits as h (user_id, fn, window_start, hits)
  values (uid, 'group_live', date_trunc('minute', now()), 1)
  on conflict (user_id, fn) do update
    set hits = case when h.window_start = excluded.window_start then h.hits + 1 else 1 end,
        window_start = excluded.window_start
  returning h.hits into n_hits;
  if n_hits > 60 then raise exception 'rate_limited' using errcode = '53400'; end if;

  select private.group_topic(g.id, g.live_epoch) into topic
    from public.cycling_groups g
   where g.id = p_group_id and g.status = 'active' and private.is_group_member(g.id);
  if topic is null then return null; end if;

  insert into private.group_looks (group_id, user_id, looked_at) values (p_group_id, uid, now())
  on conflict (group_id, user_id) do update set looked_at = excluded.looked_at;
  if random() < 0.01 then
    delete from public.live_positions where seen_at < now() - interval '12 hours';
    delete from private.group_looks where looked_at < now() - interval '1 day';
  end if;

  return jsonb_build_object('now', now(), 'topic', topic, 'members', (
    select jsonb_agg(
      jsonb_build_object('user_id', m.user_id, 'name', p.display_name, 'role', m.role,
        'seen', m.last_seen_at,
        'status', case when m.status = 'finished' and m.last_seen_at > now() - interval '12 hours'
                       then 'finished' else 'idle' end)
      || case when l.user_id is null then '{}'::jsonb
         else private.live_json(l) || jsonb_build_object('dist', round(r.distance_m)) end
      order by m.joined_at)
      from public.group_members m
      join public.profiles p on p.id = m.user_id
      left join public.live_positions l
        on l.user_id = m.user_id and l.seen_at > now() - interval '12 hours'
      left join public.rides r on r.id = l.ride_id
     where m.group_id = p_group_id and m.status <> 'left'));
end $$;

-- ------------------------------------------------------------ joining
-- 10 tries a minute (docs/06): a code now opens live positions. An unknown
-- code answers null instead of failing, because an error would undo the count.
create or replace function public.join_group(p_invite_code text, p_ride_id uuid default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  gid uuid;
  n_hits int;
begin
  if uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  insert into private.rate_hits as h (user_id, fn, window_start, hits)
  values (uid, 'join_group', date_trunc('minute', now()), 1)
  on conflict (user_id, fn) do update
    set hits = case when h.window_start = excluded.window_start then h.hits + 1 else 1 end,
        window_start = excluded.window_start
  returning h.hits into n_hits;
  if n_hits > 10 then raise exception 'rate_limited' using errcode = '53400'; end if;

  select id into gid from public.cycling_groups
   where invite_code = upper(trim(p_invite_code)) and status = 'active';
  if gid is null then return null; end if;
  if exists (select 1 from public.group_members m join public.blocks b
               on (b.blocker_id = m.user_id and b.blocked_id = uid)
               or (b.blocker_id = uid and b.blocked_id = m.user_id)
             where m.group_id = gid and m.status <> 'left') then
    return null; -- don't reveal blocks
  end if;
  if p_ride_id is not null and not exists
     (select 1 from public.rides where id = p_ride_id and user_id = uid) then
    raise exception 'ride not found' using errcode = 'P0002';
  end if;
  insert into public.group_members (group_id, user_id, ride_id)
  values (gid, uid, p_ride_id)
  on conflict (group_id, user_id) do update
    set status = case when public.group_members.status = 'left' then 'active'
                      else public.group_members.status end,
        left_at = null, last_seen_at = now(),
        ride_id = coalesce(excluded.ride_id, public.group_members.ride_id);
  return gid;
end $$;

-- ------------------------------------------------------------ upload
-- Unchanged from 20261218045402 except for the calls to publish_live and
-- 'followed' in the answer.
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

-- ------------------------------------------------------------ grants
revoke execute on function private.group_topic(uuid, int) from public, anon;
revoke execute on function private.can_hear(text) from public, anon;
revoke execute on function private.tell_group(uuid, text, jsonb) from public, anon, authenticated;
revoke execute on function private.group_member_changed() from public, anon, authenticated;
revoke execute on function private.live_json(public.live_positions) from public, anon, authenticated;
revoke execute on function private.publish_live(uuid) from public, anon, authenticated;
grant execute on function private.can_hear(text) to authenticated;
revoke execute on function public.group_live(uuid) from public, anon;
grant execute on function public.group_live(uuid) to authenticated;
revoke execute on function public.join_group(text, uuid) from public, anon;
grant execute on function public.join_group(text, uuid) to authenticated;
revoke execute on function public.sync_ride(jsonb, jsonb) from public, anon;
grant execute on function public.sync_ride(jsonb, jsonb) to authenticated;

comment on function public.group_live(uuid) is
  'Members of a group with their live places and the channel to listen on (ADR-021).';
