-- sync_ride + my_ride_history smoke test (ADR-014). Safe on any environment: creates 2 throwaway
-- users and deletes them (and everything they own) at the end. Raises on the
-- first failed assertion. Run after any change to sync_ride or ride RLS:
-- paste into the SQL editor, `psql -f`, or the Supabase MCP execute_sql.
do $$
declare
  a uuid := gen_random_uuid();  -- Asha (owner)
  b uuid := gen_random_uuid();  -- Ben (someone else)
  r1 uuid := gen_random_uuid();
  r2 uuid := gen_random_uuid();
  p1 uuid := gen_random_uuid(); p2 uuid := gen_random_uuid(); p3 uuid := gen_random_uuid();
  bad uuid := gen_random_uuid(); fut uuid := gen_random_uuid();
  bk uuid := gen_random_uuid();
  t0 timestamptz := date_trunc('second', now()) - interval '10 minutes';
  ride jsonb; pts jsonb; res jsonb; n int; st text;
begin
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  values (a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'asha.synctest@example.com', '{}', now(), now()),
         (b, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ben.synctest@example.com', '{}', now(), now());

  -- ---------------- anon cannot call it
  execute 'set local role anon';
  begin
    perform public.sync_ride('{}'::jsonb, '[]'::jsonb);
    raise exception 'S1 FAILED: anon could call sync_ride';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.my_ride_history();
    raise exception 'H4 FAILED: anon could read ride history';
  exception when insufficient_privilege then null;
  end;

  -- ---------------- Asha uploads a recording ride with 3 points
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  ride := jsonb_build_object('id', r1, 'status', 'recording', 'started_at', t0,
                             'ended_at', null, 'discovery_enabled', false, 'summary', '{}'::jsonb);
  pts := jsonb_build_array(
    jsonb_build_object('id', p1, 't', t0 + interval '2 s', 'lat', 12.9700, 'lng', 77.5900, 'acc', 5, 'alt', 910, 'spd', 5, 'hdg', 0, 'src', 'phone'),
    jsonb_build_object('id', p2, 't', t0 + interval '4 s', 'lat', 12.9701, 'lng', 77.5900, 'acc', 5, 'spd', -1, 'src', 'phone'),
    jsonb_build_object('id', bad, 't', t0 + interval '5 s', 'lat', 123.0, 'lng', 77.5900, 'acc', 5, 'src', 'phone'),
    jsonb_build_object('id', fut, 't', now() + interval '1 hour', 'lat', 12.97, 'lng', 77.59, 'acc', 5, 'src', 'phone'));
  res := public.sync_ride(ride, pts);
  assert jsonb_array_length(res->'acked') = 2, 'S2 two valid points acked: ' || res::text;
  assert res->'rejected' @> to_jsonb(array[bad, fut]) and jsonb_array_length(res->'rejected') = 2,
    'S3 out-of-range and future points rejected: ' || res::text;
  select count(*) into n from public.ride_points where ride_id = r1;
  assert n = 2, 'S4 two points stored, got ' || n;
  assert (select speed_mps from public.ride_points where id = p2) is null, 'S5 negative speed stored as null';
  assert (select user_id from public.rides where id = r1) = a, 'S6 ride owned by caller';

  -- ---------------- retry after a lost response: nothing duplicated, still acked
  res := public.sync_ride(ride, pts);
  assert jsonb_array_length(res->'acked') = 2, 'S7 retry acks the same points: ' || res::text;
  select count(*) into n from public.ride_points where ride_id = r1;
  assert n = 2, 'S8 retry inserted nothing new, got ' || n;

  -- ---------------- finish with the last point and a summary
  ride := ride || jsonb_build_object('status', 'finished', 'ended_at', t0 + interval '6 s',
    'summary', jsonb_build_object('distance_m', 22.2, 'moving_time_s', 4, 'elapsed_time_s', 6,
      'avg_speed_mps', 5.5, 'max_speed_mps', 6.1, 'elevation_gain_m', 0, 'elevation_loss_m', 0, 'calories_kcal', 1));
  res := public.sync_ride(ride, jsonb_build_array(
    jsonb_build_object('id', p3, 't', t0 + interval '6 s', 'lat', 12.9702, 'lng', 77.5900, 'acc', 4, 'src', 'phone')));
  assert res->'acked' = to_jsonb(array[p3]), 'S9 last point acked: ' || res::text;
  select status into st from public.rides where id = r1;
  assert st = 'finished', 'S10 ride finished, got ' || st;
  assert (select distance_m from public.rides where id = r1) = 22.2, 'S11 summary stored';
  assert (select extensions.st_npoints(route::extensions.geometry) from public.rides where id = r1) = 3,
    'S12 route line built from 3 points';
  assert (select start_point is not null and end_point is not null from public.rides where id = r1), 'S13 endpoints set';

  -- ---------------- history: the owner sees the ride with its route
  select count(*) into n from public.my_ride_history();
  assert n = 1, 'H1 Asha has 1 finished ride in history, got ' || n;
  assert (select route_geojson from public.my_ride_history() limit 1) like '%"LineString"%',
    'H2 history route is GeoJSON';

  -- ---------------- a late retry cannot reopen a finished ride
  res := public.sync_ride(ride || '{"status":"recording","ended_at":null}'::jsonb, '[]'::jsonb);
  assert (select status from public.rides where id = r1) = 'finished', 'S14 finished stays finished';

  -- ---------------- a new active ride closes a stale active one
  ride := jsonb_build_object('id', r2, 'status', 'recording', 'started_at', now() - interval '1 minute');
  perform public.sync_ride(ride, '[]'::jsonb);
  ride := jsonb_build_object('id', gen_random_uuid(), 'status', 'recording', 'started_at', now());
  perform public.sync_ride(ride, '[]'::jsonb);
  assert (select status from public.rides where id = r2) = 'finished', 'S15 stale active ride closed';
  select count(*) into n from public.rides where user_id = a and status in ('recording','paused');
  assert n = 1, 'S16 exactly one active ride, got ' || n;

  -- ---------------- Ben cannot write to Asha's ride
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  begin
    perform public.sync_ride(jsonb_build_object('id', r1, 'status', 'discarded', 'started_at', t0), '[]'::jsonb);
    raise exception 'S17 FAILED: Ben changed Asha''s ride';
  exception when insufficient_privilege then null;
  end;
  select count(*) into n from public.ride_points;
  assert n = 0, 'S18 Ben sees none of Asha''s points, got ' || n;
  select count(*) into n from public.my_ride_history();
  assert n = 0, 'H3 Ben''s history is empty, got ' || n;

  -- ---------------- discard removes the track; later uploads are acked and ignored
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform public.sync_ride(jsonb_build_object('id', r1, 'status', 'discarded', 'started_at', t0), '[]'::jsonb);
  select count(*) into n from public.ride_points where ride_id = r1;
  assert n = 0, 'S19 discarded ride has no points, got ' || n;
  res := public.sync_ride(jsonb_build_object('id', r1, 'status', 'finished', 'started_at', t0),
    jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 't', t0, 'lat', 12.97, 'lng', 77.59, 'acc', 5)));
  assert jsonb_array_length(res->'acked') = 1, 'S20 points for a discarded ride are acked';
  assert (select status from public.rides where id = r1) = 'discarded', 'S21 discarded stays discarded';
  select count(*) into n from public.ride_points where ride_id = r1;
  assert n = 0, 'S22 nothing stored for a discarded ride';

  -- ---------------- ride names (ADR-025)
  res := public.sync_ride(jsonb_build_object('id', r2, 'status', 'finished', 'started_at', t0,
    'title', '  Sunday hills  '), '[]'::jsonb);
  assert (select title from public.rides where id = r2) = 'Sunday hills', 'T1 name stored, trimmed';
  perform public.sync_ride(jsonb_build_object('id', r2, 'status', 'finished', 'started_at', t0), '[]'::jsonb);
  assert (select title from public.rides where id = r2) = 'Sunday hills', 'T2 an upload without title keeps the name';
  assert (select title from public.my_ride_history() h where h.id = r2) = 'Sunday hills', 'T3 history returns the name';
  perform public.sync_ride(jsonb_build_object('id', r2, 'status', 'finished', 'started_at', t0, 'title', ' '), '[]'::jsonb);
  assert (select title from public.rides where id = r2) is null, 'T4 a blank name removes it';
  update public.rides set title = 'Renamed on the server' where id = r2;
  assert (select title from public.rides where id = r2) = 'Renamed on the server', 'T5 owner renames directly';
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  update public.rides set title = 'Ben was here' where id = r2;
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  assert (select title from public.rides where id = r2) = 'Renamed on the server', 'T6 someone else can''t rename';

  -- ---------------- the ride's bike (ADR-026)
  insert into public.bikes (id, user_id, type) values (bk, a, 'road');
  perform public.sync_ride(jsonb_build_object('id', r2, 'status', 'finished', 'started_at', t0,
    'bike_id', gen_random_uuid()), '[]'::jsonb);
  assert (select bike_id from public.rides where id = r2) is null, 'K1 a bike the server doesn''t know is skipped';
  perform public.sync_ride(jsonb_build_object('id', r2, 'status', 'finished', 'started_at', t0,
    'bike_id', bk), '[]'::jsonb);
  assert (select bike_id from public.rides where id = r2) = bk, 'K2 own bike stored';
  assert (select bike_id from public.my_ride_history() h where h.id = r2) = bk, 'K3 history returns the bike';
  perform public.sync_ride(jsonb_build_object('id', r2, 'status', 'finished', 'started_at', t0), '[]'::jsonb);
  assert (select bike_id from public.rides where id = r2) = bk, 'K4 an upload without bike_id keeps it';

  -- ---------------- a ride imported from a FIT file (ADR-028)
  res := public.sync_ride(jsonb_build_object('id', r2, 'status', 'finished', 'started_at', t0),
    jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 't', t0 + interval '1 s',
      'lat', 11.0168, 'lng', 76.9558, 'acc', 0, 'src', 'file')));
  assert jsonb_array_length(res->'acked') = 1, 'F1 a point from a FIT file is stored: ' || res::text;

  -- ---------------- input limits
  begin
    perform public.sync_ride(jsonb_build_object('id', gen_random_uuid(), 'status', 'finished', 'started_at', t0),
      (select jsonb_agg(jsonb_build_object('id', gen_random_uuid())) from generate_series(1, 1001)));
    raise exception 'S23 FAILED: 1001 points accepted';
  exception when invalid_parameter_value then null;
  end;

  -- cleanup (rides and points cascade from the users)
  execute 'reset role';
  delete from auth.users where id in (a, b);
  raise notice 'ALL 38 SYNC + HISTORY + NAME + BIKE + FILE TESTS PASSED';
end $$;
