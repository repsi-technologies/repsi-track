-- Smoke test for road notes, certificates, arrival on live links and group
-- signals (ADR-037 to ADR-040). Safe on any environment: creates 3 throwaway
-- users and deletes them (and everything they own) at the end. Raises on the
-- first failed assertion. Run after any change to those functions, sync_ride
-- or share_view.
do $$
declare
  a uuid := gen_random_uuid();  -- Asha (rides, writes notes)
  b uuid := gen_random_uuid();  -- Ben (in her group)
  c uuid := gen_random_uuid();  -- Chen (stranger)
  ride_a uuid := gen_random_uuid(); ride_b uuid := gen_random_uuid(); ride_f uuid := gen_random_uuid();
  home uuid := gen_random_uuid(); dogs uuid := gen_random_uuid(); twin uuid := gen_random_uuid();
  tap uuid := gen_random_uuid(); bad uuid := gen_random_uuid(); sig uuid := gen_random_uuid();
  s1 uuid := gen_random_uuid(); s2 uuid := gen_random_uuid();
  h1 text := encode(extensions.digest('x1' || a::text, 'sha256'), 'hex');
  h2 text := encode(extensions.digest('x2' || a::text, 'sha256'), 'hex');
  ip text := encode(extensions.digest('v' || a::text, 'sha256'), 'hex');
  t0 timestamptz := date_trunc('second', now()) - interval '12 minutes';
  pts jsonb; v jsonb; w jsonb; gid uuid; inv text; cert text; n int;
begin
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  select u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         nm || '.extrastest@example.com', jsonb_build_object('display_name', nm), now(), now()
    from (values (a, 'Asha'), (b, 'Ben'), (c, 'Chen')) x(u, nm);
  update public.profiles set privacy_zone_m = 300 where id in (a, b, c);

  -- ---------------- nobody reads the tables, anon calls nothing
  execute 'set local role anon';
  begin
    perform public.road_notes_near('[[0,0]]', 1000); raise exception 'X1 FAILED: anon could read notes';
  exception when insufficient_privilege then null; end;
  begin
    perform public.certificate_view('000000000000', ip); raise exception 'X2 FAILED: anon could call certificate_view';
  exception when insufficient_privilege then null; end;
  begin
    perform 1 from public.ride_certificates; raise exception 'X3 FAILED: anon could read certificates';
  exception when insufficient_privilege then null; end;
  execute 'set local role authenticated';
  begin
    perform 1 from public.road_notes; raise exception 'X4 FAILED: a rider could read the notes table';
  exception when insufficient_privilege then null; end;
  begin
    perform 1 from public.group_signals; raise exception 'X5 FAILED: a rider could read the signals table';
  exception when insufficient_privilege then null; end;

  -- ---------------- Asha rides 3.3 km north in 10 minutes, off the coast of
  -- Somalia, where no real rider has notes
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  select jsonb_agg(jsonb_build_object('id', gen_random_uuid(), 't', t0 + make_interval(secs => g * 20),
           'lat', 2.0 + g * 0.001, 'lng', 50.0, 'acc', 5, 'spd', 5.5, 'src', 'phone') order by g)
    into pts from generate_series(0, 30) g;
  v := public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'recording', 'started_at', t0,
    'phone', jsonb_build_object('battery', 42, 'charging', false, 'eta', now() + interval '1 hour')), pts);
  assert v->'signals' = '[]'::jsonb, 'X6 no signals without a group: ' || v;

  -- ---------------- notes: one in the start zone, one on the road, a bad one
  w := public.add_road_notes(jsonb_build_array(
    jsonb_build_object('id', home, 'kind', 'dogs', 'lat', 2.001, 'lng', 50.0, 't', t0 + interval '20 s'),
    jsonb_build_object('id', dogs, 'kind', 'dogs', 'lat', 2.010, 'lng', 50.0, 't', t0 + interval '200 s'),
    jsonb_build_object('id', twin, 'kind', 'dogs', 'lat', 2.0103, 'lng', 50.0, 't', t0 + interval '206 s'),
    jsonb_build_object('id', bad, 'kind', 'police', 'lat', 2.010, 'lng', 50.0, 't', t0)));
  assert jsonb_array_length(w->'handled') = 4 and w->'known' = jsonb_build_array(twin), 'X7 stored, merged, refused: ' || w;
  w := public.add_road_notes(jsonb_build_array(
    jsonb_build_object('id', dogs, 'kind', 'dogs', 'lat', 2.010, 'lng', 50.0, 't', t0 + interval '200 s')));
  assert w->'handled' = jsonb_build_array(dogs) and w->'known' = '[]'::jsonb, 'X8 repeating is harmless: ' || w;
  w := public.road_notes_near('[[2.01, 50.0]]', 5000);
  assert jsonb_array_length(w) = 2 and (w->0->>'mine')::boolean, 'X9 her own notes: ' || w;

  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  w := public.road_notes_near('[[2.01, 50.0]]', 5000);
  assert w = '[]'::jsonb, 'X10 hidden while she rides: ' || w;

  -- ---------------- live link with arrival and battery
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform public.save_share(s1, h1, ride_a, 60, true, true, false, false, true);
  perform public.save_share(s2, h2, ride_a, 60, true, true, false, false);
  execute 'reset role';
  v := public.share_view(h1, null, ip, 't');
  assert (v->>'battery')::int = 42 and (v->>'eta')::timestamptz > now() and v->>'charging' = 'false', 'X11 arrival shown: ' || v;
  v := public.share_view(h2, null, ip, 't');
  assert not v ? 'battery' and not v ? 'eta', 'X12 off for older apps: ' || v;
  execute 'set local role authenticated';

  -- ---------------- certificate: not before the end, not half uploaded
  begin
    perform public.issue_certificate(ride_a); raise exception 'X13 FAILED: certificate during the ride';
  exception when no_data_found then null; end;
  perform public.sync_ride(jsonb_build_object('id', ride_a, 'status', 'finished', 'started_at', t0,
    'ended_at', t0 + interval '600 s', 'reached_safely', true,
    'summary', jsonb_build_object('distance_m', 3300, 'moving_time_s', 590)), '[]'::jsonb);
  begin
    perform public.issue_certificate(ride_a, false, null, 100); raise exception 'X14 FAILED: half uploaded';
  exception when no_data_found then null; end;
  v := public.issue_certificate(ride_a, true, '  Test ride ', 31);
  cert := v->>'code';
  assert cert ~ '^[0-9A-HJKMNP-TV-Z]{12}$' and v->>'title' = 'Test ride' and v->>'rider_name' = 'Asha', 'X15 issued: ' || v;
  assert (v->'facts'->>'distance_m')::int = 3300 and (v->'facts'->>'points')::int = 31
     and (v->'facts'->>'gaps')::int = 0 and (v->'facts'->>'on_time_pct')::int = 100
     and (v->'facts'->>'fast_m')::int = 0 and (v->'facts'->>'moving_s')::int = 590, 'X16 facts: ' || (v->'facts');
  assert public.issue_certificate(ride_a)->>'code' = cert, 'X17 one per ride';

  -- ---------------- a stranger can't see, make or withdraw it
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  select count(*) into n from public.ride_certificates;
  assert n = 0, 'X18 certificates are private';
  delete from public.ride_certificates where code = cert;
  begin
    perform public.issue_certificate(ride_a); raise exception 'X19 FAILED: someone else''s ride';
  exception when no_data_found then null; end;

  -- ---------------- now Chen sees the note on the road, not the one at home
  w := public.road_notes_near('[[2.0, 50.0], [2.03, 50.0]]', 200);
  assert jsonb_array_length(w) = 1 and w->0->>'id' = dogs::text and not (w->0->>'mine')::boolean
     and (w->0->>'days_left')::int = 60 and not w->0 ? 'user_id', 'X20 released without the start zone: ' || w;
  perform public.answer_road_note(home, false);
  perform public.answer_road_note(dogs, false);
  assert public.road_notes_near('[[2.01, 50.0]]', 5000) = '[]'::jsonb, 'X21 gone for whoever said so';
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  assert jsonb_array_length(public.road_notes_near('[[2.01, 50.0]]', 5000)) = 1, 'X22 one answer isn''t enough';
  perform public.answer_road_note(dogs, false);
  execute 'reset role';
  select count(*) into n from public.road_notes where id in (home, dogs);
  assert n = 1, 'X23 two answers take it away; a hidden note can''t be voted on';
  begin
    perform public.road_notes_near('[[2.0, 50.0], [2.03, 50.0]]', 5000); raise exception 'X24 FAILED: wide search along a line';
  exception when invalid_parameter_value then null; end;

  -- ---------------- the certificate from outside, and "reached safely"
  v := public.certificate_view(cert, ip);
  assert v->>'name' = 'Asha' and (v->'route'->0->>0)::numeric >= 2.0027 and (v->'route'->-1->>0)::numeric <= 2.0273, 'X25 route without both ends: ' || v;
  assert public.certificate_view('000000000000', ip) is null, 'X26 unknown code';
  v := public.share_view(h1, null, ip, 't');
  assert (v->>'safe')::boolean and v->>'state' = 'finished' and not v ? 'battery', 'X27 reached safely: ' || v;
  alter table public.rides disable trigger rides_updated_at;
  update public.rides set updated_at = now() - interval '2 hours' where id = ride_a;
  assert public.share_view(h1, null, ip, 't') is not null, 'X28 still there two hours later';
  update public.rides set reached_safely = false, updated_at = now() - interval '2 hours' where id = ride_a;
  assert public.share_view(h1, null, ip, 't') is null, 'X29 without it, gone after ten minutes';
  alter table public.rides enable trigger rides_updated_at;

  -- ---------------- a ride from a file gets no certificate
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  select jsonb_agg(p || jsonb_build_object('id', gen_random_uuid(), 'src', 'file')) into pts from jsonb_array_elements(pts) p;
  perform public.sync_ride(jsonb_build_object('id', ride_f, 'status', 'finished', 'started_at', t0, 'ended_at', t0 + interval '600 s'), pts);
  begin
    perform public.issue_certificate(ride_f); raise exception 'X30 FAILED: certificate for a file';
  exception when invalid_parameter_value then null; end;

  -- ---------------- signals: members only, others only, not when blocked
  select g.group_id, g.invite_code into gid, inv from public.create_group('Extras test', null) g;
  perform set_config('request.jwt.claims', json_build_object('sub', c, 'role', 'authenticated')::text, true);
  begin
    perform public.send_group_signal(gid, 'wait', gen_random_uuid()); raise exception 'X31 FAILED: a stranger signalled';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  perform public.join_group(inv);
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform public.send_group_signal(gid, 'puncture', sig);
  perform public.send_group_signal(gid, 'puncture', sig);
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  v := public.sync_ride(jsonb_build_object('id', ride_b, 'status', 'recording', 'started_at', t0), '[]'::jsonb);
  assert jsonb_array_length(v->'signals') = 1 and v->'signals'->0->>'signal' = 'puncture'
     and v->'signals'->0->>'name' = 'Asha' and v->'signals'->0->>'id' = sig::text, 'X32 Ben hears it once: ' || v;
  insert into public.blocks (blocker_id, blocked_id) values (b, a);
  v := public.sync_ride(jsonb_build_object('id', ride_b, 'status', 'recording', 'started_at', t0), '[]'::jsonb);
  assert v->'signals' = '[]'::jsonb, 'X33 not from someone he blocked: ' || v;
  execute 'reset role';

  -- ---------------- everything goes with the account
  delete from private.share_hits where key in ('ip:' || ip, 'cert:' || ip, 'link:' || h1, 'link:' || h2);
  delete from public.cycling_groups where id = gid;
  delete from auth.users where id in (a, b, c);
  select (select count(*) from public.road_notes where user_id = a)
       + (select count(*) from public.ride_certificates where user_id = a)
       + (select count(*) from public.group_signals where user_id = a) into n;
  assert n = 0, 'X34 nothing left behind';
  raise notice 'ride extras smoke test: all passed';
end $$;
