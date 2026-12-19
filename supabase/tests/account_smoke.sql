-- Account deletion, blocking and reporting. Creates 4 throwaway users and
-- deletes them at the end; stops at the first failed assertion.
do $$
declare
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
  c uuid := gen_random_uuid(); d uuid := gen_random_uuid();
  ride uuid := gen_random_uuid();
  g1 uuid; g2 uuid; g3 uuid; code1 text; code3 text; n int; u uuid;
begin
  foreach u in array array[a, b, c, d] loop
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
    values (u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            u || '@accounttest.invalid', '{"display_name":"Tester"}', now(), now());
  end loop;

  -- Asha leads g1 with Ben and Chen, and is alone in g2.
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  insert into public.emergency_contacts (name, phone_e164) values ('Mum', '+919876543210');
  perform public.sync_ride(jsonb_build_object('id', ride, 'status', 'recording', 'started_at', now()),
    jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 't', now(), 'lat', 12.97, 'lng', 77.59, 'acc', 5)));
  select x.group_id, x.invite_code into g1, code1 from public.create_group('One', ride) x;
  select x.group_id into g2 from public.create_group('Two') x;
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  perform public.join_group(code1);
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  perform public.join_group(code1);

  -- Reports: only about someone from the group, and only through the function.
  perform public.report_rider(b, g1, 'Harassment', '  ');
  select count(*) into n from public.reports where reported_id = b and details is null and status = 'open';
  assert n = 1, 'A1 report saved';
  begin
    perform public.report_rider(d, g1, 'Harassment');
    raise exception 'A2 FAILED: reported a stranger';
  exception when no_data_found then null; end;
  begin
    insert into public.reports (reported_id, reason) values (b, 'direct');
    raise exception 'A3 FAILED: wrote a report directly';
  exception when insufficient_privilege then null; end;

  -- Chen blocks Ben: Chen isn't the leader, so Chen leaves and can't see Ben.
  perform public.block_rider(b);
  select count(*) into n from public.my_blocks();
  assert n = 1, 'A4 one blocked rider';
  assert public.group_live(g1) is null, 'A5 Chen has left the group';
  assert public.join_group(code1) is null, 'A6 no way back while Ben is there';
  begin
    perform public.block_rider(d);
    raise exception 'A7 FAILED: blocked a stranger';
  exception when no_data_found then null; end;
  delete from public.blocks where blocked_id = b;
  select count(*) into n from public.my_blocks();
  assert n = 0, 'A8 unblocked';
  assert public.join_group(code1) = g1, 'A9 can join again';

  -- Dev leads g3 and blocks Ben: Ben is taken out, Dev stays.
  perform set_config('request.jwt.claims', json_build_object('sub', d, 'role', 'authenticated')::text, true);
  select x.group_id, x.invite_code into g3, code3 from public.create_group('Three') x;
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  perform public.join_group(code3);
  perform set_config('request.jwt.claims', json_build_object('sub', d, 'role', 'authenticated')::text, true);
  perform public.block_rider(b);
  assert jsonb_array_length(public.group_live(g3)->'members') = 1, 'A10 only Dev is left';
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  assert public.group_live(g3) is null, 'A11 Ben is out';

  -- Asha deletes her account.
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform public.delete_my_account();
  execute 'reset role';
  assert not exists (select 1 from auth.users where id = a), 'A12 sign-in gone';
  assert not exists (select 1 from public.profiles where id = a), 'A13 profile gone';
  assert not exists (select 1 from public.rides where user_id = a), 'A14 rides gone';
  assert not exists (select 1 from public.ride_points where user_id = a), 'A15 points gone';
  assert not exists (select 1 from public.live_positions where user_id = a), 'A16 live place gone';
  assert not exists (select 1 from public.emergency_contacts where user_id = a), 'A17 contacts gone';
  assert not exists (select 1 from public.cycling_groups where id = g2), 'A18 her empty group gone';
  assert (select leader_id = b and created_by is null and status = 'active'
            from public.cycling_groups where id = g1), 'A19 Ben leads the group now';
  assert (select role from public.group_members where group_id = g1 and user_id = b) = 'leader', 'A20 role';
  assert exists (select 1 from auth.users where id = b), 'A21 nobody else deleted';

  -- Not for visitors.
  execute 'set local role anon';
  begin
    perform public.delete_my_account();
    raise exception 'A22 FAILED: anon could call delete_my_account';
  exception when insufficient_privilege then null; end;
  execute 'reset role';

  delete from auth.users where id in (b, c, d);
  assert not exists (select 1 from public.cycling_groups where id in (g1, g3)), 'A23 last members gone, groups gone';
  raise notice 'ALL ACCOUNT TESTS PASSED';
end $$;
