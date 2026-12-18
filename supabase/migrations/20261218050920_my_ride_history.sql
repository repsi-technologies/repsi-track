-- Ride history from the server (docs/06 → my_ride_history): finished rides
-- of the caller with a simplified route, so a reinstalled app or a second
-- phone still shows past rides. Security invoker: rides RLS applies.
create or replace function public.my_ride_history(p_limit int default 100)
returns table (
  id uuid,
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
  select r.id, r.started_at, r.ended_at, r.distance_m, r.moving_time_s,
         r.elapsed_time_s, r.avg_speed_mps, r.max_speed_mps,
         r.elevation_gain_m, r.elevation_loss_m, r.calories_kcal,
         -- ~3 m tolerance keeps the line light for a list thumbnail and map
         extensions.st_asgeojson(
           extensions.st_simplify(r.route::extensions.geometry, 0.00003), 6)
    from public.rides r
   where r.user_id = (select auth.uid()) and r.status = 'finished'
   order by r.started_at desc
   limit least(greatest(p_limit, 1), 500);
$$;

revoke execute on function public.my_ride_history(int) from public, anon;
grant execute on function public.my_ride_history(int) to authenticated;
