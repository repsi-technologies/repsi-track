-- auto_join_nearby smoke test (ADR-015). Safe on any environment: creates 7
-- throwaway riders and deletes them (and their groups) at the end. Raises on
-- the first failed assertion. Run after any change to auto-join or group RLS:
-- paste into the SQL editor, `psql -f`, or the Supabase MCP execute_sql.
--
-- Map (metres from a base point, "now"; everyone rides north at 5 m/s unless noted)
--   E  +100 north           discoverable but did NOT opt in to auto-join
--   A     0                 opted in
--   D  -100        rides SOUTH (oncoming)
--   C  -100, 150 m east     parallel street
--   B  -250                 same road, behind A
--   F  -350                 same road; starts inside its hidden start zone
--   G  -400                 same road; blocked by B
do $$
declare
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); c uuid := gen_random_uuid();
  d uuid := gen_random_uuid(); e uuid := gen_random_uuid(); f uuid := gen_random_uuid();
  g uuid := gen_random_uuid();
  ra uuid := gen_random_uuid(); rb uuid := gen_random_uuid(); rc uuid := gen_random_uuid();
  rd uuid := gen_random_uuid(); re uuid := gen_random_uuid(); rf uuid := gen_random_uuid();
  rg uuid := gen_random_uuid();
  lat0 constant float8 := 12.9800;
  lng0 constant float8 := 77.5900;
  rec record;
  n int;
  gid uuid;
  gname text;
  g1 uuid;
  i int;
begin
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  select u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         lower(nm) || '.autojointest@example.com', jsonb_build_object('display_name', nm || ' Test'), now(), now()
    from (values (a, 'Asha'), (b, 'Ben'), (c, 'Chitra'), (d, 'Dev'),
                 (e, 'Esha'), (f, 'Farid'), (g, 'Gita')) v(u, nm);
  update public.profiles set discovery_enabled = true, auto_join_nearby = (id <> e)
   where id in (a, b, c, d, e, f, g);

  for rec in select * from (values
      (a, ra,    0::float8,   0::float8,  1),
      (b, rb, -250,           0,          1),
      (c, rc, -100,         150,          1),
      (d, rd, -100,           0,         -1),
      (e, re,  100,           0,          1),
      (f, rf, -350,           0,          1),
      (g, rg, -400,           0,          1)) v(u, r, north, east, dir)
  loop
    -- start_point stays null while recording (sync_ride sets it at finish),
    -- so the hidden start zone is measured from each ride's first point.
    insert into public.rides (id, user_id, status, started_at, discovery_enabled)
    values (rec.r, rec.u, 'recording', now() - interval '20 minutes', true);
    insert into public.ride_points (id, ride_id, user_id, recorded_at, geog, accuracy_m, speed_mps)
    select gen_random_uuid(), rec.r, rec.u, now() - make_interval(secs => s),
           extensions.st_setsrid(extensions.st_makepoint(
             lng0 + rec.east / 108480.0,
             lat0 + (rec.north - rec.dir * s * 5) / 111320.0), 4326)::extensions.geography,
           5, 5
      from generate_series(0, 170, 10) s;
  end loop;
  -- F's ride started 250 m back (first point): still inside its 300 m hidden zone
  delete from public.ride_points where ride_id = rf and recorded_at < now() - interval '55 seconds';
  insert into public.blocks (blocker_id, blocked_id) values (b, g);

  -- ---------------- consent lives in the schema
  begin
    update public.profiles set discovery_enabled = false where id = a;
    raise exception 'J1 FAILED: auto-join stayed on with discovery off';
  exception when check_violation then null;
  end;

  -- ---------------- anon cannot call it
  execute 'set local role anon';
  begin
    perform public.auto_join_nearby(ra);
    raise exception 'J2 FAILED: anon could call auto_join_nearby';
  exception when insufficient_privilege then null;
  end;

  -- ---------------- Asha: skips Esha (no consent), Dev (oncoming), Chitra (parallel); pairs with Ben
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  -- a ride with "Find riders heading my way" off is never matched, either side (FR-24)
  execute 'reset role';
  update public.rides set discovery_enabled = false where id = rb;
  execute 'set local role authenticated';
  select count(*) into n from public.auto_join_nearby(ra);
  assert n = 0, 'J24 Ben''s ride has discovery off, so no match, got ' || n;
  execute 'reset role';
  update public.rides set discovery_enabled = true where id = rb;
  update public.rides set discovery_enabled = false where id = ra;
  execute 'set local role authenticated';
  select count(*) into n from public.auto_join_nearby(ra);
  assert n = 0, 'J25 Asha''s own ride has discovery off, so no match, got ' || n;
  execute 'reset role';
  update public.rides set discovery_enabled = true where id = ra;
  -- Ben's ride only began 250 m back: inside his hidden start zone, so not offered
  delete from public.ride_points where ride_id = rb and recorded_at < now() - interval '55 seconds';
  execute 'set local role authenticated';
  select count(*) into n from public.auto_join_nearby(ra);
  assert n = 0, 'J26 a rider still inside their hidden start zone is not offered to others, got ' || n;
  execute 'reset role';
  insert into public.ride_points (id, ride_id, user_id, recorded_at, geog, accuracy_m, speed_mps)
  select gen_random_uuid(), rb, b, now() - make_interval(secs => s),
         extensions.st_setsrid(extensions.st_makepoint(lng0, lat0 + (-250 - s * 5) / 111320.0), 4326)::extensions.geography,
         5, 5
    from generate_series(60, 170, 10) s;
  execute 'set local role authenticated';
  select count(*), max(x.group_id::text)::uuid, max(x.group_name) into n, g1, gname
    from public.auto_join_nearby(ra) x;
  assert n = 1, 'J3 Asha is put in a group, got ' || n;
  assert gname = 'Ben & Asha ride', 'J4 group named from first names, got ' || coalesce(gname, 'null');
  select count(*) into n from public.group_members where group_id = g1;
  assert n = 2, 'J5 only Asha and Ben are in it, got ' || n;
  assert (select role from public.group_members where group_id = g1 and user_id = b) = 'leader', 'J6 Ben leads';
  assert (select not announced from public.group_members where group_id = g1 and user_id = b), 'J7 Ben not told yet';
  assert (select joined_via from public.group_members where group_id = g1 and user_id = a) = 'auto', 'J8 joined_via auto';
  assert (select origin = 'discovery' and accepts_auto_join from public.cycling_groups where id = g1),
    'J9 auto group is a discovery group that accepts auto-join';
  select count(*) into n from public.auto_join_nearby(ra);
  assert n = 0, 'J10 no second group for Asha, got ' || n;

  -- ---------------- Ben is told once
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select count(*), max(x.group_id::text)::uuid into n, gid from public.auto_join_nearby(rb) x;
  assert n = 1 and gid = g1, 'J11 Ben hears about the group once';
  select count(*) into n from public.auto_join_nearby(rb);
  assert n = 0, 'J12 ...and only once, got ' || n;

  -- ---------------- Chitra on the parallel street joins nobody, even a group that accepts auto-join
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  select count(*) into n from public.auto_join_nearby(rc);
  assert n = 0, 'J13 parallel street is not the same route, got ' || n;

  -- ---------------- Esha never opted in
  perform set_config('request.jwt.claims', json_build_object('sub', e, 'role', 'authenticated')::text, true);
  select count(*) into n from public.auto_join_nearby(re);
  assert n = 0, 'J14 no opt-in, no auto-join, got ' || n;

  -- ---------------- someone else's ride id does nothing (Chitra is opted in)
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  select count(*) into n from public.auto_join_nearby(rb);
  assert n = 0, 'J15 cannot use another rider''s ride, got ' || n;

  -- ---------------- one-tap leave sticks for the rest of the ride
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform public.leave_group(g1);
  select count(*) into n from public.auto_join_nearby(ra);
  assert n = 0, 'J16 Asha is not re-joined after leaving, got ' || n;

  -- ---------------- Farid is inside his hidden start zone, then rides out of it
  perform set_config('request.jwt.claims', json_build_object('sub', f, 'role', 'authenticated')::text, true);
  select count(*) into n from public.auto_join_nearby(rf);
  assert n = 0, 'J17 nothing while inside the hidden start zone, got ' || n;
  execute 'reset role';
  insert into public.ride_points (id, ride_id, user_id, recorded_at, geog, accuracy_m, speed_mps)
  select gen_random_uuid(), rf, f, now() - make_interval(secs => s),
         extensions.st_setsrid(extensions.st_makepoint(lng0, lat0 + (-350 - s * 5) / 111320.0), 4326)::extensions.geography,
         5, 5
    from generate_series(60, 170, 10) s;
  execute 'set local role authenticated';
  select count(*), max(x.group_id::text)::uuid into n, gid from public.auto_join_nearby(rf) x;
  assert n = 1 and gid = g1, 'J18 Farid joins the existing group that accepts auto-join';
  assert (select joined_via = 'auto' and announced from public.group_members where group_id = g1 and user_id = f),
    'J19 Farid joined by auto-join and was told';

  -- ---------------- Gita: blocked by Ben, so not into Ben's group; fine once unblocked
  perform set_config('request.jwt.claims', json_build_object('sub', g, 'role', 'authenticated')::text, true);
  select count(*) into n from public.auto_join_nearby(rg);
  assert n = 0, 'J20 blocks keep riders apart, got ' || n;
  execute 'reset role';
  delete from public.blocks where blocker_id = b and blocked_id = g;
  execute 'set local role authenticated';
  select count(*), max(x.group_id::text)::uuid into n, gid from public.auto_join_nearby(rg) x;
  assert n = 1 and gid = g1, 'J21 Gita joins once the block is gone';

  -- ---------------- members see each other through the usual RLS; outsiders don't
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  select count(*) into n from public.group_members where group_id = g1;
  assert n = 0, 'J22 non-members cannot read the group, got ' || n;

  -- ---------------- rate limit: 10 calls a minute (Chitra has made 2)
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  for i in 1..8 loop perform 1 from public.auto_join_nearby(rc); end loop;
  begin
    perform 1 from public.auto_join_nearby(rc);
    raise exception 'J23 FAILED: 11th call in a minute was allowed';
  exception when sqlstate '53400' then null;
  end;

  -- cleanup (groups first: their leader references a profile)
  execute 'reset role';
  delete from public.cycling_groups where leader_id in (a, b, c, d, e, f, g)
                                      or created_by in (a, b, c, d, e, f, g);
  delete from private.rate_hits where user_id in (a, b, c, d, e, f, g);
  delete from auth.users where id in (a, b, c, d, e, f, g);
  raise notice 'ALL 26 AUTO-JOIN TESTS PASSED';
end $$;
