-- Live group map smoke test (ADR-021). Safe on any environment: creates 4
-- throwaway users and deletes them (and everything they own) at the end.
-- Raises on the first failed assertion. Run after any change to sync_ride,
-- publish_live, group_live, join_group, leave_group or the Realtime policy.
do $$
declare
  a uuid := gen_random_uuid();  -- Asha (leads, rides)
  b uuid := gen_random_uuid();  -- Ben (member, rides later)
  c uuid := gen_random_uuid();  -- Chen (stranger)
  d uuid := gen_random_uuid();  -- Dev (joins, then leaves)
  ride_a uuid := gen_random_uuid(); ride_a2 uuid := gen_random_uuid(); ride_b uuid := gen_random_uuid();
  t0 timestamptz := date_trunc('second', now()) - interval '10 minutes';
  gid uuid; code text; topic text; old_topic text; v jsonb; m jsonb; n int; i int; pts jsonb;
  has_day boolean := exists (select 1 from pg_inherits where inhparent = 'realtime.messages'::regclass
                              and inhrelid::regclass::text like '%' || to_char(now() at time zone 'utc', 'YYYY_MM_DD'));
begin
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  select u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         nm || '.livetest@example.com', jsonb_build_object('display_name', nm), now(), now()
    from (values (a, 'Asha'), (b, 'Ben'), (c, 'Chen'), (d, 'Dev')) x(u, nm);

  -- ---------------- a ride without a group leaves no live position
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  v := public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'recording', 'started_at', t0),
    jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 't', t0, 'lat', 12.97, 'lng', 77.59, 'acc', 5, 'src', 'phone')));
  assert jsonb_array_length(v->'acked') = 1 and v->'followed' = 'null', 'G1 upload without a group: ' || v;
  select count(*) into n from public.live_positions;
  assert n = 0, 'G2 no group, no live position';

  -- ---------------- group, code, wrong code
  select g.group_id, g.invite_code into gid, code from public.create_group('Live test', null) g;
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  assert public.join_group('00000000') is null, 'G3 unknown code answers null';
  assert public.join_group(code) = gid, 'G4 Ben joins';
  perform set_config('request.jwt.claims', json_build_object('sub', d, 'role', 'authenticated')::text, true);
  assert public.join_group(code) = gid, 'G5 Dev joins';

  -- ---------------- still inside the start zone: there, but no place
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  v := public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'recording', 'started_at', t0),
    jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 't', t0 + interval '20 s', 'lat', 12.971, 'lng', 77.59, 'acc', 5, 'spd', 5, 'src', 'phone')));
  assert not (v->>'followed')::boolean, 'G6 nobody rides or looks yet: ' || v;
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select count(*) into n from public.live_positions where user_id = a and hidden and geog is null and speed_mps is null;
  assert n = 1, 'G7 hidden row holds no place';
  v := public.group_live(gid);
  select x into m from jsonb_array_elements(v->'members') x where x->>'user_id' = a::text;
  assert m->>'status' = 'active' and (m->>'hidden')::boolean and not m ? 'lat', 'G8 riding, place hidden: ' || m;
  select x into m from jsonb_array_elements(v->'members') x where x->>'user_id' = b::text;
  assert m->>'status' = 'idle' and m->>'name' = 'Ben', 'G9 Ben is not riding: ' || m;
  assert jsonb_array_length(v->'members') = 3, 'G10 three members';

  -- ---------------- 1 km on: members see the place, the rider is followed
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  select jsonb_agg(jsonb_build_object('id', gen_random_uuid(), 't', t0 + make_interval(secs => 20 + g * 20),
           'lat', 12.971 + g * 0.001, 'lng', 77.59, 'acc', 5, 'spd', 5.5, 'hdg', 0, 'src', 'phone') order by g)
    into pts from generate_series(1, 9) g;
  v := public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'recording', 'started_at', t0,
    'summary', jsonb_build_object('distance_m', 1112)), pts);
  assert (v->>'followed')::boolean, 'G11 Ben has the map open: ' || v;
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select count(*) into n from public.live_positions where user_id = a and geog is not null;
  assert n = 1, 'G12 member reads the live position';
  v := public.group_live(gid);
  topic := v->>'topic';
  select x into m from jsonb_array_elements(v->'members') x where x->>'user_id' = a::text;
  assert (m->>'lat')::numeric = 12.98 and (m->>'lng')::numeric = 77.59 and (m->>'spd')::numeric = 5.5
     and (m->>'dist')::numeric = 1112 and m->>'role' = 'leader', 'G13 place and numbers: ' || m;

  -- ---------------- the channel: members listen, nobody sends
  assert private.can_hear(topic), 'G14 member may listen';
  assert not private.can_hear('group:' || gid) and not private.can_hear('user:' || b), 'G15 only the exact channel';
  perform set_config('realtime.topic', topic, true);
  if has_day then
    select count(*) into n from realtime.messages where realtime.messages.topic = v->>'topic';
    assert n > 0, 'G16 member reads the channel''s messages';
  end if;
  begin
    insert into realtime.messages (topic, extension, event, payload, private)
    values (topic, 'broadcast', 'pos', '{}', true);
    raise exception 'G17 FAILED: a phone could send on the channel';
  exception
    when insufficient_privilege then null;
    when check_violation then  -- no table for today yet, so RLS was never asked
      assert not has_day, 'G17 unexpected';
  end;

  -- ---------------- a stranger gets nothing
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  select count(*) into n from public.live_positions;
  assert n = 0, 'G18 stranger reads no live position';
  assert public.group_live(gid) is null, 'G19 stranger gets no list and no channel name';
  assert not private.can_hear(topic), 'G20 stranger may not listen';
  select count(*) into n from realtime.messages;
  assert n = 0, 'G21 stranger reads no message';
  begin
    perform private.publish_live(ride_a);
    raise exception 'G22 FAILED: a rider could call publish_live';
  exception when insufficient_privilege then null; end;

  execute 'set local role anon';
  begin
    perform public.group_live(gid); raise exception 'G23 FAILED: anon could call group_live';
  exception when insufficient_privilege then null; end;
  begin
    perform 1 from public.live_positions; raise exception 'G24 FAILED: anon could read live_positions';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  select count(*) into n from realtime.messages;
  assert n = 0, 'G25 anon reads no message';

  -- ---------------- a member leaves: their old channel goes quiet
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', d, 'role', 'authenticated')::text, true);
  assert private.can_hear(topic), 'G26 Dev could listen while a member';
  perform public.leave_group(gid);
  old_topic := topic;
  assert not private.can_hear(old_topic), 'G27 ex-member may not listen';
  select count(*) into n from public.live_positions;
  assert n = 0 and public.group_live(gid) is null, 'G28 ex-member reads nothing';
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  topic := public.group_live(gid)->>'topic';
  assert topic <> old_topic and private.can_hear(topic) and not private.can_hear(old_topic),
    'G29 the channel has a new name after someone left';
  execute 'reset role';
  if has_day then
    select count(*) into n from realtime.messages x where x.topic = old_topic and x.event = 'member'
       and x.payload->>'user_id' = d::text and x.payload->>'status' = 'left';
    assert n = 1, 'G30 the others were told on the old channel';
  end if;

  -- ---------------- silent, then back; nobody is removed
  update public.live_positions set seen_at = now() - interval '20 minutes' where user_id = a;
  execute 'set local role authenticated';
  v := public.group_live(gid);
  select x into m from jsonb_array_elements(v->'members') x where x->>'user_id' = a::text;
  assert jsonb_array_length(v->'members') = 2 and m ? 'lat'
     and (m->>'seen')::timestamptz < now() - interval '19 minutes', 'G31 silent for 20 min: still a member, last place kept: ' || m;
  execute 'reset role';
  update public.live_positions set seen_at = now() - interval '3 hours' where user_id = a;
  execute 'set local role authenticated';
  select x into m from jsonb_array_elements(public.group_live(gid)->'members') x where x->>'user_id' = a::text;
  select count(*) into n from public.live_positions;
  assert not m ? 'lat' and m->>'status' = 'active' and n = 0, 'G32 after two hours the place is gone, the member stays: ' || m;
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  v := public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'paused', 'started_at', t0), '[]'::jsonb);
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select x into m from jsonb_array_elements(public.group_live(gid)->'members') x where x->>'user_id' = a::text;
  assert m->>'status' = 'paused' and m ? 'lat', 'G33 back, and paused: ' || m;

  -- ---------------- Ben rides too: they follow each other without looking
  v := public.sync_ride(jsonb_build_object('id', ride_b, 'status', 'recording', 'started_at', t0),
    jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 't', t0, 'lat', 12.95, 'lng', 77.59, 'acc', 5, 'src', 'phone'),
                      jsonb_build_object('id', gen_random_uuid(), 't', t0 + interval '200 s', 'lat', 12.96, 'lng', 77.59, 'acc', 5, 'src', 'phone')));
  execute 'reset role';
  delete from private.group_looks where group_id = gid;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  v := public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'recording', 'started_at', t0), '[]'::jsonb);
  assert (v->>'followed')::boolean, 'G34 another member is riding: ' || v;
  select x into m from jsonb_array_elements(public.group_live(gid)->'members') x where x->>'user_id' = b::text;
  assert (m->>'lat')::numeric = 12.96, 'G35 Asha sees Ben: ' || m;

  -- ---------------- back into the start zone: the place goes again
  v := public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'recording', 'started_at', t0),
    jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 't', t0 + interval '500 s', 'lat', 12.9705, 'lng', 77.59, 'acc', 5, 'src', 'phone')));
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select x into m from jsonb_array_elements(public.group_live(gid)->'members') x where x->>'user_id' = a::text;
  assert (m->>'hidden')::boolean and not m ? 'lat' and m->>'status' = 'active', 'G36 hidden near the start again: ' || m;

  -- ---------------- finished: no place, still a member
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'finished', 'started_at', t0, 'ended_at', now()), '[]'::jsonb);
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select x into m from jsonb_array_elements(public.group_live(gid)->'members') x where x->>'user_id' = a::text;
  assert m->>'status' = 'finished' and not m ? 'lat', 'G37 finished without a place: ' || m;

  -- ---------------- a late upload of an old ride doesn't end the new one
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform public.sync_ride(jsonb_build_object('id', ride_a2, 'status', 'recording', 'started_at', now()), '[]'::jsonb);
  perform public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'finished', 'started_at', t0, 'ended_at', now()), '[]'::jsonb);
  select x into m from jsonb_array_elements(public.group_live(gid)->'members') x where x->>'user_id' = a::text;
  assert m->>'status' = 'active' and not m ? 'lat' and not (m->>'hidden')::boolean, 'G38 new ride, no GPS yet: ' || m;

  -- ---------------- limits
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  begin
    for i in 1..11 loop perform public.join_group('00000000'); end loop;
    raise exception 'G39 FAILED: no limit on guessing codes';
  exception when sqlstate '53400' then null; end;

  execute 'reset role';
  delete from public.cycling_groups where id = gid;
  delete from auth.users where id in (a, b, c, d);
  raise notice 'group live smoke test: all passed (channel messages checked: %)', has_day;
end $$;
