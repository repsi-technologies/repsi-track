-- Journeys + popular routes smoke test (ADR-027). Safe on any environment:
-- creates 5 throwaway users and deletes them (and everything they own) at the
-- end. Raises on the first failed assertion. Run after changing journeys,
-- popular_cells, journey_progress or the profile opt-in:
-- paste into the SQL editor, `psql -f`, or the Supabase MCP execute_sql.
do $$
declare
  u uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  -- u[1] Asha (journey owner), u[2] Ben (her group), u[3] Chen, u[4] Devi (sharers), u[5] Eve (stranger)
  gid uuid; code text; jid uuid := gen_random_uuid(); res jsonb; n int; i int;
  line text := 'SRID=4326;LINESTRING(77.00 11.00, 77.10 11.00, 77.20 11.00)';  -- ~22 km east
begin
  for i in 1..5 loop
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
    values (u[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'routes' || i || '.smoketest@example.com', jsonb_build_object('display_name', 'Rider' || i || ' Test'), now(), now());
  end loop;

  -- Everyone rode the same road yesterday; only u[2..4] share.
  for i in 1..5 loop
    insert into public.rides (id, user_id, status, started_at, ended_at, distance_m, route, start_point, end_point)
    values (gen_random_uuid(), u[i], 'finished', now() - interval '1 day', now() - interval '23 hours', 22000,
            line::extensions.geography, 'SRID=4326;POINT(77.00 11.00)', 'SRID=4326;POINT(77.20 11.00)');
  end loop;
  update public.profiles set share_popular = true where id in (u[2], u[3], u[4]);

  -- ---------------- anon has nothing
  execute 'set local role anon';
  begin
    perform public.popular_cells(10.9, 76.9, 11.1, 77.3);
    raise exception 'P1 FAILED: anon read popular routes';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.journeys limit 1;
    raise exception 'P2 FAILED: anon read journeys';
  exception when insufficient_privilege then null;
  end;

  -- ---------------- popular cells: 3 sharers, k = 3, zones trimmed
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', u[5], 'role', 'authenticated')::text, true);
  res := public.popular_cells(10.9, 76.9, 11.1, 77.3);
  assert jsonb_array_length(res->'cells') > 0, 'P3 the shared road shows: ' || res::text;
  assert not exists (select 1 from jsonb_array_elements(res->'cells') c where (c->>'riders')::int < 3),
    'P4 no cell with fewer than 3 riders';
  assert not exists (select 1 from jsonb_array_elements(res->'cells') c where (c->>'riders')::int > 3),
    'P5 riders who don''t share are not counted';
  -- Small box → 0.001° cells (~110 m): untrimmed, a cell would sit at 77.0005.
  res := public.popular_cells(10.96, 76.96, 11.04, 77.04);
  assert abs((res->>'cell_deg')::float8 - 0.001) < 1e-9, 'P6a fine cells: ' || res::text;
  assert jsonb_array_length(res->'cells') > 0, 'P6b fine cells found: ' || res::text;
  assert not exists (select 1 from jsonb_array_elements(res->'cells') c where (c->>'lng')::float8 < 77.002),
    'P6 nothing within ~300 m of the start: ' || res::text;

  execute 'reset role';
  update public.profiles set share_popular = false where id = u[4];
  execute 'set local role authenticated';
  res := public.popular_cells(10.9, 76.9, 11.1, 77.3);
  assert jsonb_array_length(res->'cells') = 0, 'P7 two sharers are not enough: ' || res::text;
  begin
    perform public.popular_cells(0, 0, 10, 10);
    raise exception 'P8 FAILED: a 10° box was accepted';
  exception when invalid_parameter_value then null;
  end;

  -- ---------------- journeys: owner and group only
  perform set_config('request.jwt.claims', json_build_object('sub', u[1], 'role', 'authenticated')::text, true);
  select g.group_id, g.invite_code into gid, code from public.create_group('Journey test') g;
  perform set_config('request.jwt.claims', json_build_object('sub', u[2], 'role', 'authenticated')::text, true);
  perform public.join_group(code);
  perform set_config('request.jwt.claims', json_build_object('sub', u[1], 'role', 'authenticated')::text, true);
  insert into public.journeys (id, group_id, name, from_label, from_lat, from_lng, to_label, to_lat, to_lng,
                               route_coords, distance_m, starts_on, finish_by)
  values (jid, gid, 'Test journey', 'A', 11, 77, 'B', 11, 77.2,
          '[[77.0,11.0],[77.1,11.0],[77.2,11.0]]', 22000, current_date - 2, current_date + 2);
  assert (select route is not null from public.journeys where id = jid), 'J1 route line built';

  select count(*) into n from public.journey_progress(jid);
  assert n = 2, 'J2 owner and member listed, got ' || n;
  assert (select ridden_m from public.journey_progress(jid) p where p.is_me) = 22000, 'J3 Asha''s ride counts';
  assert (select name from public.journey_progress(jid) p where not p.is_me) = 'Rider2', 'J4 first names only';

  perform set_config('request.jwt.claims', json_build_object('sub', u[2], 'role', 'authenticated')::text, true);
  select count(*) into n from public.journeys where id = jid;
  assert n = 1, 'J5 a group member sees the journey';
  update public.journeys set name = 'Ben was here' where id = jid;

  perform set_config('request.jwt.claims', json_build_object('sub', u[5], 'role', 'authenticated')::text, true);
  select count(*) into n from public.journeys;
  assert n = 0, 'J6 a stranger sees no journey';
  select count(*) into n from public.journey_progress(jid);
  assert n = 0, 'J7 a stranger gets no progress';
  begin
    insert into public.journeys (id, group_id, name, from_label, from_lat, from_lng, to_label, to_lat, to_lng,
                                 route_coords, distance_m, starts_on, finish_by)
    values (gen_random_uuid(), gid, 'Sneak', 'A', 11, 77, 'B', 11, 78,
            '[[77,11],[78,11]]', 100000, current_date, current_date);
    raise exception 'J8 FAILED: a stranger put a journey into the group';
  exception when insufficient_privilege then null;
  end;

  -- ---------------- planner cache is server-only
  begin
    perform 1 from public.route_cache limit 1;
    raise exception 'J9 FAILED: a rider read the route cache';
  exception when insufficient_privilege then null;
  end;
  assert public.route_quota(), 'J10 the planner quota lets a signed-in rider in';

  execute 'reset role';
  assert (select name from public.journeys where id = jid) = 'Test journey', 'J11 a member can''t rename it';

  delete from public.cycling_groups where id = gid;
  delete from auth.users where id = any(u);
  raise notice 'ALL 21 ROUTES TESTS PASSED';
end $$;
