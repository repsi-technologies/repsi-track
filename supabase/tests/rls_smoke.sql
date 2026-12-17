-- RLS + RPC smoke test. Safe on any environment: creates 3 throwaway users and
-- deletes them at the end. Raises an exception on the first failed assertion.
-- Run: paste into the SQL editor, or `psql -f`, or via the Supabase MCP execute_sql.
do $$
declare
  a uuid := gen_random_uuid();  -- Asha
  b uuid := gen_random_uuid();  -- Ben (joins Asha's group)
  c uuid := gen_random_uuid();  -- Chen (stranger)
  ride_a uuid := gen_random_uuid();
  gid uuid; code text; n int; ok boolean;

  procedure_as text;
begin
  -- setup as postgres
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  values (a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'asha.rlstest@example.com', '{"display_name":"Asha"}', now(), now()),
         (b, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ben.rlstest@example.com', '{}', now(), now()),
         (c, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'chen.rlstest@example.com', '{}', now(), now());

  select count(*) into n from public.profiles where id in (a, b, c);
  assert n = 3, 'T1 profile trigger should create 3 profiles, got ' || n;
  assert (select display_name from public.profiles where id = a) = 'Asha', 'T2 display_name from metadata';
  assert (select display_name from public.profiles where id = b) = 'ben.rlstest', 'T3 display_name from email';

  -- ---------------- act as Asha
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';

  insert into public.rides (id, status, started_at, start_point)
  values (ride_a, 'recording', now(), 'SRID=4326;POINT(77.59 12.97)');
  insert into public.emergency_contacts (name, phone_e164) values ('Mum', '+919876543210');
  select count(*) into n from public.profiles;
  assert n = 1, 'T4 Asha sees only her own profile, got ' || n;

  begin
    insert into public.rides (id, user_id, status, started_at) values (gen_random_uuid(), b, 'finished', now());
    raise exception 'T5 FAILED: Asha inserted a ride for Ben';
  exception when insufficient_privilege then null; -- RLS violation expected
  end;

  begin
    insert into public.rides (id, status, started_at) values (gen_random_uuid(), 'recording', now());
    raise exception 'T6 FAILED: second active ride allowed';
  exception when unique_violation then null;
  end;

  begin
    insert into public.ride_points (id, ride_id, user_id, recorded_at, geog, accuracy_m)
    values (gen_random_uuid(), ride_a, a, now(), 'SRID=4326;POINT(77.59 12.97)', 5);
    raise exception 'T7 FAILED: client inserted ride_points directly';
  exception when insufficient_privilege then null;
  end;

  select g.group_id, g.invite_code into gid, code from public.create_group('Morning Loop', ride_a) g;
  assert code ~ '^[0-9A-HJKMNP-TV-Z]{8}$', 'T8 invite code format: ' || code;

  -- ---------------- act as Ben
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select count(*) into n from public.rides;
  assert n = 0, 'T9 Ben cannot see Asha''s ride';
  select count(*) into n from public.emergency_contacts;
  assert n = 0, 'T10 Ben cannot see Asha''s contacts';
  select count(*) into n from public.cycling_groups;
  assert n = 0, 'T11 non-member cannot see group';

  perform public.join_group(lower(code));
  select count(*) into n from public.group_member_profiles(gid);
  assert n = 2, 'T12 member directory shows 2, got ' || n;
  select count(*) into n from public.profiles;
  assert n = 1, 'T13 co-member still cannot read full profiles table';

  -- ---------------- live position visibility (written as service role)
  execute 'reset role';
  insert into public.live_positions (user_id, ride_id, geog, recorded_at, status)
  values (a, ride_a, 'SRID=4326;POINT(77.59 12.97)', now(), 'active');
  execute 'set local role authenticated';

  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select count(*) into n from public.live_positions;
  assert n = 1, 'T14 group member sees Asha''s live position';

  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  select count(*) into n from public.live_positions;
  assert n = 0, 'T15 stranger cannot see live position';
  select count(*) into n from public.group_member_profiles(gid);
  assert n = 0, 'T16 stranger gets empty member directory';

  -- leader leaves → leadership passes to Ben
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform public.leave_group(gid);
  execute 'reset role';
  assert (select leader_id from public.cycling_groups where id = gid) = b, 'T17 leadership transferred';

  -- after Asha left, Ben no longer sees her live position
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select count(*) into n from public.live_positions;
  assert n = 0, 'T18 ex-member position hidden';

  -- ---------------- anon has nothing
  execute 'set local role anon';
  begin
    perform 1 from public.rides limit 1;
    raise exception 'T19 FAILED: anon could select rides';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.join_group(code);
    raise exception 'T20 FAILED: anon could call join_group';
  exception when insufficient_privilege then null;
  end;

  -- cleanup
  execute 'reset role';
  delete from public.cycling_groups where id = gid;
  delete from auth.users where id in (a, b, c);
  raise notice 'ALL 20 RLS TESTS PASSED';
end $$;
