-- Ride certificates (ADR-038). The server works the numbers out from the
-- points it holds, freezes them and hands out a code. Anyone with the code
-- sees them through the certificate-view Edge Function; anon reads nothing.
--
-- What it shows that can't be made up afterwards: how many points reached the
-- server within 15 minutes of being recorded. What it can't show: who rode,
-- and on what. The page says so.

create table public.ride_certificates (
  id uuid primary key default gen_random_uuid(),
  ride_id uuid not null unique references public.rides on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  code text not null unique check (code ~ '^[0-9A-HJKMNP-TV-Z]{12}$'),
  rider_name text not null,
  title text check (char_length(title) <= 80),
  facts jsonb not null,
  show_route boolean not null default false,
  route extensions.geography(LineString,4326),
  issued_at timestamptz not null default now()
);
create index ride_certificates_user_idx on public.ride_certificates (user_id);
alter table public.ride_certificates enable row level security;
create policy ride_certificates_select_self on public.ride_certificates for select to authenticated
  using (user_id = (select auth.uid()));
create policy ride_certificates_delete_self on public.ride_certificates for delete to authenticated
  using (user_id = (select auth.uid()));
revoke all on public.ride_certificates from public, anon, authenticated;
grant select, delete on public.ride_certificates to authenticated;

-- 60 bits from the secure generator, without letters that look alike.
create function private.certificate_code()
returns text language sql volatile set search_path = '' as $$
  select string_agg(substr('0123456789ABCDEFGHJKMNPQRSTVWXYZ', get_byte(b, i) % 32 + 1, 1), '')
    from (select extensions.gen_random_bytes(12) as b) r, generate_series(0, 11) i;
$$;
revoke execute on function private.certificate_code() from public, anon, authenticated;

-- p_points: how many points the phone has for this ride, so that one which is
-- only partly uploaded isn't certified; null when the phone doesn't know.
-- A ride has one certificate; asking again returns it.
create function public.issue_certificate(
  p_ride_id uuid, p_show_route boolean default false,
  p_title text default null, p_points int default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  r public.rides;
  prof public.profiles;
  cert public.ride_certificates;
  f record;
  zone int;
  line extensions.geography;
begin
  if not private.hit('issue_certificate', 6) then
    raise exception 'rate_limited' using errcode = '53400';
  end if;
  select * into r from public.rides where id = p_ride_id and user_id = uid for update;
  if not found or r.status <> 'finished' then
    raise exception 'ride_not_uploaded' using errcode = 'P0002';
  end if;
  select * into cert from public.ride_certificates where ride_id = r.id;
  if not found then
    with p as (
      select recorded_at, received_at, source, geog,
             extract(epoch from recorded_at - lag(recorded_at) over w) as dt,
             extensions.st_distance(geog, lag(geog) over w) as d
        from public.ride_points where ride_id = r.id
      window w as (order by recorded_at, id)
    )
    select count(*) as n,
           count(*) filter (where source <> 'phone' and source <> 'repsi_hw') as foreign_n,
           min(recorded_at) as first_at, max(recorded_at) as last_at,
           coalesce(sum(d), 0) as metres,
           coalesce(sum(dt) filter (where dt < 120 and d >= dt * 0.5), 0) as moving_s,
           count(*) filter (where dt >= 120) as gaps,
           coalesce(max(dt) filter (where dt >= 120), 0) as longest_gap_s,
           coalesce(sum(d) filter (where dt >= 120), 0) as gap_m,
           coalesce(sum(d) filter (where dt > 0 and d / dt > 80 / 3.6), 0) as fast_m,
           count(*) filter (where received_at - recorded_at <= interval '15 minutes') as on_time
      into f from p;
    if f.n < coalesce(p_points, 0) * 0.99 then
      raise exception 'ride_not_uploaded' using errcode = 'P0002';
    end if;
    if f.foreign_n > 0 then
      raise exception 'ride_imported' using errcode = '22023';
    end if;
    -- The shorter of both distances: GPS wander makes the sum too long.
    if f.n < 20 or least(f.metres, coalesce(nullif(r.distance_m, 0), f.metres)) < 1000 then
      raise exception 'ride_too_short' using errcode = '22023';
    end if;

    select * into prof from public.profiles where id = uid;
    if p_show_route then
      -- For good and for everyone, so never less than 300 m.
      zone := greatest(prof.privacy_zone_m, 300);
      select case when count(*) >= 2 then extensions.st_simplify(
               extensions.st_makeline(p.geog::extensions.geometry order by p.recorded_at, p.id), 0.00005)::extensions.geography end
        into line from public.ride_points p
       where p.ride_id = r.id
         and not extensions.st_dwithin(p.geog, r.start_point, zone)
         and not extensions.st_dwithin(p.geog, r.end_point, zone);
    end if;
    insert into public.ride_certificates
      (ride_id, user_id, code, rider_name, title, show_route, route, facts)
    values (r.id, uid, private.certificate_code(), prof.display_name,
            nullif(left(btrim(p_title), 80), ''), coalesce(p_show_route, false), line,
            jsonb_build_object(
              'started_at', f.first_at, 'ended_at', f.last_at,
              'distance_m', round(least(f.metres, coalesce(nullif(r.distance_m, 0), f.metres))::numeric),
              'moving_s', round(least(f.moving_s, coalesce(nullif(r.moving_time_s, 0), f.moving_s))),
              'points', f.n,
              'gaps', f.gaps, 'longest_gap_s', round(f.longest_gap_s), 'gap_m', round(f.gap_m::numeric),
              'fast_m', round(f.fast_m::numeric),
              'on_time_pct', floor(100.0 * f.on_time / f.n)))
    returning * into cert;
  end if;
  return jsonb_build_object('id', cert.id, 'code', cert.code, 'issued_at', cert.issued_at,
    'rider_name', cert.rider_name, 'title', cert.title, 'show_route', cert.show_route, 'facts', cert.facts);
end $$;

-- What anyone with the code sees, or null. A ride the rider deleted takes its
-- certificate along.
create function public.certificate_view(p_code text, p_ip_hash text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  n_hits int;
  c public.ride_certificates;
begin
  insert into private.share_hits as h (key, window_start, hits)
  values ('cert:' || coalesce(p_ip_hash, '?'), date_trunc('minute', now()), 1)
  on conflict (key) do update
    set hits = case when h.window_start = excluded.window_start then h.hits + 1 else 1 end,
        window_start = excluded.window_start
  returning h.hits into n_hits;
  if n_hits > 30 then raise exception 'rate_limited' using errcode = '53400'; end if;

  select x.* into c from public.ride_certificates x
    join public.rides r on r.id = x.ride_id and r.status = 'finished'
   where x.code = p_code;
  if not found then return null; end if;
  return jsonb_build_object(
    'code', c.code, 'issued_at', c.issued_at, 'name', c.rider_name, 'title', c.title, 'facts', c.facts,
    'route', case when c.show_route and c.route is not null then
      (select jsonb_agg(jsonb_build_array(round(extensions.st_y(d.geom)::numeric, 5),
                                          round(extensions.st_x(d.geom)::numeric, 5)) order by d.path)
         from extensions.st_dumppoints(c.route::extensions.geometry) d) end);
end $$;

revoke execute on function public.issue_certificate(uuid, boolean, text, int) from public, anon;
revoke execute on function public.certificate_view(text, text) from public, anon, authenticated;
grant execute on function public.issue_certificate(uuid, boolean, text, int) to authenticated;
grant execute on function public.certificate_view(text, text) to service_role;
