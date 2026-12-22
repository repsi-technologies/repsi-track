-- The bike garage (ADR-026): a rider's bikes, which one a ride was on, and
-- a photo of each bike if the rider adds one.
--
-- bikes: owner only, for every operation. Ids are made on the phone
-- (UUIDv7), so a bike added offline keeps its id. One default per rider.
-- rides.bike_id: set through sync_ride (private.apply_ride_details) or by a
-- plain update; either way only to one of the rider's own bikes.
-- Storage: private bucket bike-photos, path {user_id}/{bike_id}.jpg; a
-- rider reads and writes only their own folder. Nobody else ever sees a
-- bike or its photo.

create table public.bikes (
  id uuid primary key,
  user_id uuid not null references public.profiles on delete cascade,
  type text not null check (type in
    ('road','gravel','mtb','hybrid','tt','ebike','fixie','folding','kids','other')),
  brand text not null default '' check (char_length(brand) <= 40),
  model text not null default '' check (char_length(model) <= 40),
  nickname text not null default '' check (char_length(nickname) <= 40),
  photo_path text check (photo_path is null or photo_path like user_id::text || '/%'),
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index bikes_user_idx on public.bikes (user_id);
create unique index bikes_one_default on public.bikes (user_id) where is_default;
create trigger bikes_updated_at before update on public.bikes
  for each row execute function public.set_updated_at();

alter table public.bikes enable row level security;
create policy bikes_all_self on public.bikes for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
revoke all on public.bikes from anon;
grant select, insert, update, delete on public.bikes to authenticated;

-- 50 bikes is a big stable; more is a script.
create or replace function private.limit_bikes()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.bikes where user_id = new.user_id) >= 50 then
    raise exception 'too_many_bikes' using errcode = '23514';
  end if;
  return new;
end $$;
revoke execute on function private.limit_bikes() from public, anon, authenticated;
create trigger bikes_limit before insert on public.bikes
  for each row execute function private.limit_bikes();

-- A ride's bike. A removed bike leaves its rides without one.
alter table public.rides
  add column bike_id uuid references public.bikes on delete set null;
create index rides_bike_idx on public.rides (bike_id) where bike_id is not null;

-- rides_all_self lets a rider update their own rides, so a direct update
-- could point at someone else's bike id. Refuse that.
create or replace function private.ride_bike_is_own()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.bike_id is not null and not exists (
       select 1 from public.bikes b where b.id = new.bike_id and b.user_id = new.user_id) then
    raise exception 'not_your_bike' using errcode = '42501';
  end if;
  return new;
end $$;
revoke execute on function private.ride_bike_is_own() from public, anon, authenticated;
create trigger rides_bike_is_own before insert or update of bike_id on public.rides
  for each row execute function private.ride_bike_is_own();

-- sync_ride's hook gets the bike. A bike the server doesn't know yet (added
-- offline, not uploaded) is skipped, not an error: the phone sends the ride
-- again once the bike is up.
create or replace function private.apply_ride_details(p_ride_id uuid, p_uid uuid, p_ride jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  bike uuid;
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
end $$;
revoke execute on function private.apply_ride_details(uuid, uuid, jsonb) from public, anon, authenticated;

-- History returns the bike too.
drop function public.my_ride_history(int);
create function public.my_ride_history(p_limit int default 100)
returns table (
  id uuid,
  title text,
  bike_id uuid,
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
  select r.id, r.title, r.bike_id, r.started_at, r.ended_at, r.distance_m, r.moving_time_s,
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

-- ------------------------------------------------------------ photos
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('bike-photos', 'bike-photos', false, 2097152, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

create policy bike_photos_own on storage.objects for all to authenticated
  using (bucket_id = 'bike-photos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'bike-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
