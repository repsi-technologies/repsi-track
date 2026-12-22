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
  bike_a uuid := gen_random_uuid(); bike_a2 uuid := gen_random_uuid();
  bike_b uuid := gen_random_uuid(); ride_b uuid := gen_random_uuid();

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

  -- ---------------- bikes: owner only (ADR-026)
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  insert into public.bikes (id, user_id, type, brand, model, is_default)
  values (bike_a, a, 'road', 'Giant', 'TCR', true);
  update public.rides set bike_id = bike_a where id = ride_a;
  assert (select bike_id from public.rides where id = ride_a) = bike_a, 'B1 Asha puts her ride on her bike';
  begin
    insert into public.bikes (id, user_id, type, is_default) values (bike_a2, a, 'mtb', true);
    raise exception 'B2 FAILED: two default bikes';
  exception when unique_violation then null;
  end;
  insert into public.bikes (id, user_id, type) values (bike_a2, a, 'mtb');

  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select count(*) into n from public.bikes;
  assert n = 0, 'B3 Ben sees none of Asha''s bikes, got ' || n;
  update public.bikes set nickname = 'mine now' where id = bike_a;
  delete from public.bikes where id = bike_a2;
  begin
    insert into public.bikes (id, user_id, type) values (gen_random_uuid(), a, 'road');
    raise exception 'B4 FAILED: Ben added a bike for Asha';
  exception when insufficient_privilege then null;
  end;
  insert into public.bikes (id, user_id, type, is_default) values (bike_b, b, 'gravel', true);
  insert into public.rides (id, status, started_at) values (ride_b, 'finished', now());
  begin
    update public.rides set bike_id = bike_a where id = ride_b;
    raise exception 'B5 FAILED: Ben put his ride on Asha''s bike';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into storage.objects (bucket_id, name) values ('bike-photos', a::text || '/x.jpg');
    raise exception 'B6 FAILED: Ben wrote into Asha''s photo folder';
  exception when insufficient_privilege then null;
  end;
  execute 'reset role';
  assert (select nickname from public.bikes where id = bike_a) = '', 'B7 Ben''s update changed nothing';
  assert exists (select 1 from public.bikes where id = bike_a2), 'B8 Ben''s delete removed nothing';
  delete from public.bikes where id = bike_a;
  assert (select bike_id from public.rides where id = ride_a) is null, 'B9 a removed bike leaves its rides';
  execute 'set local role anon';
  begin
    perform 1 from public.bikes limit 1;
    raise exception 'B10 FAILED: anon could select bikes';
  exception when insufficient_privilege then null;
  end;

  -- ---------------- Garmin (ADR-028): tokens unreadable, inbox own only
  execute 'reset role';
  insert into public.garmin_links (user_id, garmin_user_id, access_token) values (a, 'g-asha', 'secret');
  insert into public.garmin_inbox (user_id, summary_id, file_path) values (a, 's1', a::text || '/s1.fit');
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  begin
    perform 1 from public.garmin_links limit 1;
    raise exception 'G1 FAILED: a rider could read Garmin tokens';
  exception when insufficient_privilege then null;
  end;
  assert (select count(*) from public.garmin_inbox) = 1, 'G2 Asha sees her inbox';
  update public.garmin_inbox set status = 'imported' where user_id = a;
  begin
    update public.garmin_inbox set file_path = 'x' where user_id = a;
    raise exception 'G3 FAILED: rider changed an inbox file path';
  exception when insufficient_privilege then null;
  end;
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  assert (select count(*) from public.garmin_inbox) = 0, 'G4 Ben sees none of Asha''s inbox';
  update public.garmin_inbox set status = 'skipped';
  execute 'reset role';
  assert (select status from public.garmin_inbox where user_id = a) = 'imported', 'G5 Ben''s update changed nothing';
  execute 'set local role anon';
  begin
    perform 1 from public.garmin_inbox limit 1;
    raise exception 'G6 FAILED: anon could select the Garmin inbox';
  exception when insufficient_privilege then null;
  end;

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
  raise notice 'ALL 36 RLS TESTS PASSED (20 + 10 bikes + 6 Garmin)';
end $$;
