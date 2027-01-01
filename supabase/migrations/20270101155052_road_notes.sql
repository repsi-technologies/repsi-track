-- Notes on the road (ADR-037): dogs, a broken road, drinking water, a
-- puncture shop. Fixed kinds, no free text. Written by one rider, told to the
-- next ones, never with a name.
--
-- Both tables have RLS on and no policies: riders reach them only through the
-- functions below, which never say who wrote a note or when exactly.
--
-- Hidden zones (docs/04): a note is for others only once the ride it was made
-- on has finished, and not if it lies in that ride's hidden start or finish.
-- Until then only its writer sees it.

create table public.road_notes (
  id uuid primary key,
  user_id uuid not null references public.profiles on delete cascade,
  kind text not null check (kind in ('dogs','bad_road','water','puncture')),
  geog extensions.geography(Point,4326) not null,
  noted_at timestamptz not null,
  expires_at timestamptz not null,
  is_public boolean not null default false,
  created_at timestamptz not null default now()
);
create index road_notes_geog_idx on public.road_notes using gist (geog);
create index road_notes_user_idx on public.road_notes (user_id, noted_at);
alter table public.road_notes enable row level security;
revoke all on public.road_notes from public, anon, authenticated;

create table public.road_note_votes (
  note_id uuid not null references public.road_notes on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  still boolean not null,
  voted_at timestamptz not null default now(),
  primary key (note_id, user_id)
);
create index road_note_votes_user_idx on public.road_note_votes (user_id);
alter table public.road_note_votes enable row level security;
revoke all on public.road_note_votes from public, anon, authenticated;

-- How long a note counts when nobody confirms it: dogs move on, a tap stays.
create function private.road_note_life(p_kind text)
returns interval language sql immutable set search_path = '' as $$
  select case p_kind when 'dogs' then interval '60 days'
                     when 'bad_road' then interval '120 days'
                     else interval '365 days' end;
$$;

-- Decides for a rider's notes in a stretch of time whether others may see
-- them: only those of a finished ride, outside its hidden start and finish.
create function private.release_road_notes(p_uid uuid, p_from timestamptz, p_to timestamptz)
returns void language sql security definer set search_path = '' as $$
  update public.road_notes n
     set is_public = exists (
           select 1 from public.rides r
            where r.user_id = n.user_id and r.status = 'finished'
              and r.start_point is not null and r.end_point is not null
              and n.noted_at between r.started_at and r.ended_at)
         and not exists (
           select 1 from public.rides r join public.profiles p on p.id = r.user_id
            where r.user_id = n.user_id and p.privacy_zone_m > 0
              and n.noted_at between r.started_at and coalesce(r.ended_at, 'infinity')
              and (extensions.st_dwithin(n.geog, r.start_point, p.privacy_zone_m)
                   or extensions.st_dwithin(n.geog, r.end_point, p.privacy_zone_m)))
   where n.user_id = p_uid and n.noted_at between p_from and p_to;
$$;
revoke execute on function private.road_note_life(text) from public, anon, authenticated;
revoke execute on function private.release_road_notes(uuid, timestamptz, timestamptz) from public, anon, authenticated;

-- The finish is known late, and moves when the last points come in later.
create function private.ride_finished_notes()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform private.release_road_notes(new.user_id, new.started_at, coalesce(new.ended_at, now()));
  return null;
end $$;
revoke execute on function private.ride_finished_notes() from public, anon, authenticated;
create trigger rides_release_notes after update of start_point, end_point on public.rides
  for each row when (new.status = 'finished' and new.end_point is not null)
  execute function private.ride_finished_notes();

-- p_notes: [{id, kind, lat, lng, t}], at most 50. Returns
--   handled: ids the phone needn't send again (stored, or never acceptable)
--   known:   the part of those that was there already; the older note stays
--            and counts as confirmed
-- An id in neither list went over the daily limit: send it again later.
create function public.add_road_notes(p_notes jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  handled uuid[] := '{}';
  known uuid[] := '{}';
  today int;
  n jsonb;
  nid uuid;
  k text;
  noted timestamptz;
  lat float8;
  lng float8;
  place extensions.geography;
  twin uuid;
begin
  if not private.hit('add_road_notes', 20) then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  if jsonb_typeof(p_notes) is distinct from 'array' or jsonb_array_length(p_notes) > 50 then
    raise exception 'invalid_notes' using errcode = '22023';
  end if;
  if random() < 0.01 then
    delete from public.road_notes where expires_at < now() - interval '30 days';
  end if;
  select count(*) into today from public.road_notes
   where user_id = uid and created_at > now() - interval '1 day';

  for n in select * from jsonb_array_elements(p_notes) loop
    begin
      nid := (n->>'id')::uuid;
    exception when others then
      continue;
    end;
    continue when nid is null;
    begin
      k := n->>'kind';
      noted := (n->>'t')::timestamptz;
      lat := (n->>'lat')::float8;
      lng := (n->>'lng')::float8;
    exception when others then
      k := null;
    end;
    if k is null or k not in ('dogs','bad_road','water','puncture')
       or noted is null or noted > now() + interval '5 minutes' or noted < now() - interval '30 days'
       or lat is null or lat not between -90 and 90
       or lng is null or lng not between -180 and 180
       or exists (select 1 from public.road_notes where id = nid) then
      handled := handled || nid;
      continue;
    end if;
    place := extensions.st_setsrid(extensions.st_makepoint(lng, lat), 4326)::extensions.geography;

    -- The same thing at the same place: one note, confirmed once more.
    select id into twin from public.road_notes r
     where r.kind = k and (r.is_public or r.user_id = uid) and r.expires_at > now()
       and extensions.st_dwithin(r.geog, place, 75)
     order by extensions.st_distance(r.geog, place) limit 1;
    if twin is not null then
      perform private.vote_road_note(twin, uid, true);
      handled := handled || nid;
      known := known || nid;
      continue;
    end if;

    exit when today >= 100;
    insert into public.road_notes (id, user_id, kind, geog, noted_at, expires_at)
    values (nid, uid, k, place, least(noted, now()), now() + private.road_note_life(k));
    today := today + 1;
    handled := handled || nid;
    -- Written offline, and the ride is over already.
    perform private.release_road_notes(uid, least(noted, now()), least(noted, now()));
  end loop;
  return jsonb_build_object('handled', to_jsonb(handled), 'known', to_jsonb(known));
end $$;

-- One answer per rider and note; the last one counts. Two riders in a row who
-- say it's gone take it away.
create function private.vote_road_note(p_id uuid, p_uid uuid, p_still boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare
  note public.road_notes;
begin
  select * into note from public.road_notes where id = p_id for update;
  if not found or not (note.is_public or note.user_id = p_uid) then return; end if;
  if note.user_id = p_uid then
    if p_still then
      update public.road_notes set expires_at = now() + private.road_note_life(kind) where id = p_id;
    else
      delete from public.road_notes where id = p_id;
    end if;
    return;
  end if;
  insert into public.road_note_votes as v (note_id, user_id, still) values (p_id, p_uid, p_still)
  on conflict (note_id, user_id) do update set still = excluded.still, voted_at = now();
  if p_still then
    update public.road_notes set expires_at = now() + private.road_note_life(kind) where id = p_id;
  elsif (select count(*) from public.road_note_votes v
          where v.note_id = p_id and not v.still
            and v.voted_at > coalesce((select max(s.voted_at) from public.road_note_votes s
                                        where s.note_id = p_id and s.still), '-infinity')) >= 2 then
    delete from public.road_notes where id = p_id;
  end if;
end $$;
revoke execute on function private.vote_road_note(uuid, uuid, boolean) from public, anon, authenticated;

-- "Still there?" An unknown id is no error: the note may have expired.
create function public.answer_road_note(p_id uuid, p_still boolean)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not private.hit('answer_road_note', 30) then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  perform private.vote_road_note(p_id, auth.uid(), coalesce(p_still, true));
end $$;

-- Notes near a line of [lat, lng] pairs (at most 2000, within 1 km), or around
-- one place (within 20 km). Whole days only: the exact time would say when
-- somebody was there.
create function public.road_notes_near(p_line jsonb, p_within_m int)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  n int;
  area extensions.geography;
  found jsonb;
begin
  if not private.hit('road_notes_near', 30) then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  if jsonb_typeof(p_line) is distinct from 'array' then
    raise exception 'invalid_line' using errcode = '22023';
  end if;
  n := jsonb_array_length(p_line);
  if n not between 1 and 2000 or p_within_m is null
     or p_within_m not between 1 and (case when n = 1 then 20000 else 1000 end) then
    raise exception 'invalid_line' using errcode = '22023';
  end if;
  begin
    select case when n = 1 then (array_agg(g))[1]::extensions.geography
                else extensions.st_makeline(g order by i)::extensions.geography end
      into area
      from (select i, extensions.st_setsrid(extensions.st_makepoint((p->>1)::float8, (p->>0)::float8), 4326) as g
              from jsonb_array_elements(p_line) with ordinality as x(p, i)
             where (p->>0)::float8 between -90 and 90 and (p->>1)::float8 between -180 and 180) pts;
  exception when others then
    raise exception 'invalid_line' using errcode = '22023';
  end;
  if area is null then raise exception 'invalid_line' using errcode = '22023'; end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', id, 'kind', kind, 'lat', lat, 'lng', lng, 'mine', mine,
           'days_ago', greatest(0, floor(extract(epoch from now() - noted_at) / 86400))::int,
           'days_left', greatest(1, ceil(extract(epoch from expires_at - now()) / 86400))::int)), '[]')
    into found
    from (select r.id, r.kind, r.noted_at, r.expires_at, r.user_id = uid as mine,
                 round(extensions.st_y(r.geog::extensions.geometry)::numeric, 5) as lat,
                 round(extensions.st_x(r.geog::extensions.geometry)::numeric, 5) as lng
            from public.road_notes r
           where r.expires_at > now() and (r.is_public or r.user_id = uid)
             and extensions.st_dwithin(r.geog, area, p_within_m)
             and not exists (select 1 from public.road_note_votes v
                              where v.note_id = r.id and v.user_id = uid and not v.still)
           order by extensions.st_distance(r.geog, area)
           limit 3000) near;
  return found;
end $$;

revoke execute on function public.add_road_notes(jsonb) from public, anon;
revoke execute on function public.answer_road_note(uuid, boolean) from public, anon;
revoke execute on function public.road_notes_near(jsonb, int) from public, anon;
grant execute on function public.add_road_notes(jsonb) to authenticated;
grant execute on function public.answer_road_note(uuid, boolean) to authenticated;
grant execute on function public.road_notes_near(jsonb, int) to authenticated;
