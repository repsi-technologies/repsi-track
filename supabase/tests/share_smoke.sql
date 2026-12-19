-- Live share links smoke test (ADR-019). Safe on any environment: creates 2
-- throwaway users and deletes them (and everything they own) at the end.
-- Raises on the first failed assertion. Run after any change to share_view,
-- save_share or sync_ride.
do $$
declare
  a uuid := gen_random_uuid();  -- Asha (rides and shares)
  b uuid := gen_random_uuid();  -- Ben (someone else)
  ride uuid := gen_random_uuid();
  s1 uuid := gen_random_uuid(); s2 uuid := gen_random_uuid(); s3 uuid := gen_random_uuid();
  h1 text := encode(extensions.digest('one' || a::text, 'sha256'), 'hex');
  h2 text := encode(extensions.digest('two' || a::text, 'sha256'), 'hex');
  h3 text := encode(extensions.digest('three' || a::text, 'sha256'), 'hex');
  ip text := encode(extensions.digest('viewer' || a::text, 'sha256'), 'hex');
  t0 timestamptz := date_trunc('second', now()) - interval '10 minutes';
  v jsonb; pts jsonb; n int; i int; j jsonb;
begin
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  values (a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'asha.sharetest@example.com', '{"display_name":"Asha Rao"}', now(), now()),
         (b, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ben.sharetest@example.com', '{}', now(), now());
  update public.profiles set display_name = 'Asha Rao', privacy_zone_m = 300 where id = a;

  -- ---------------- only the Edge Function's role can look
  execute 'set local role anon';
  begin
    perform public.share_view(h1, null, ip, 't'); raise exception 'L1 FAILED: anon could call share_view';
  exception when insufficient_privilege then null; end;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  begin
    perform public.share_view(h1, null, ip, 't'); raise exception 'L2 FAILED: a rider could call share_view';
  exception when insufficient_privilege then null; end;

  -- ---------------- a link made before the ride is uploaded
  begin
    perform public.save_share(s1, h1, ride, 60, false, true, true, true);
    raise exception 'L3 FAILED: link to an unknown ride';
  exception when no_data_found then null; end;
  perform public.save_share(s1, h1, null, 60, false, true, true, true);
  execute 'reset role';
  v := public.share_view(h1, null, ip, 't');
  assert v->>'state' = 'waiting' and v->>'name' = 'Asha' and not v ? 'points', 'L4 waiting, first name only: ' || v;

  -- ---------------- riding north: 20 points, 111 m apart
  select jsonb_agg(jsonb_build_object('id', gen_random_uuid(), 't', t0 + make_interval(secs => g * 20),
           'lat', 12.97 + g * 0.001, 'lng', 77.59, 'acc', 5, 'spd', 5.5, 'src', 'phone') order by g)
    into pts from generate_series(0, 19) g;
  execute 'set local role authenticated';
  perform public.sync_ride(jsonb_build_object('id', ride, 'status', 'recording', 'started_at', t0,
    'summary', jsonb_build_object('distance_m', 2109, 'moving_time_s', 380)), pts);
  perform public.save_share(s1, h1, ride, 60, false, true, true, true);
  perform public.save_share(s2, h2, ride, 1440, true, false, false, false);
  execute 'reset role';
  v := public.share_view(h1, null, ip, 't');
  assert v->>'state' = 'live' and (v->>'full')::boolean, 'L5 live: ' || v;
  assert jsonb_array_length(v->'points') = 17, 'L6 start zone hidden, got ' || jsonb_array_length(v->'points');
  assert (v->'points'->0->>0)::numeric = 12.973 and (v->'points'->16->>0)::numeric = 12.989, 'L7 order: ' || (v->'points');
  assert (v->>'distance_m')::numeric = 2109 and (v->>'speed_mps')::numeric = 5.5, 'L8 numbers: ' || v;
  assert (v->>'seen_at')::timestamptz > now() - interval '1 minute' and (v->>'last_at')::timestamptz < now() - interval '2 minutes', 'L25 in touch though standing still: ' || v;

  -- ---------------- name, numbers and route switched off
  v := public.share_view(h2, null, ip, 't');
  assert v->>'name' is null and not v ? 'distance_m' and not v ? 'speed_mps', 'L9 hidden fields: ' || v;
  assert jsonb_array_length(v->'points') = 1 and (v->'points'->0->>0)::numeric = 12.989, 'L10 latest place only: ' || v;

  -- ---------------- next look: only what arrived since
  update public.ride_points set received_at = now() - interval '1 minute' where ride_id = ride;
  v := public.share_view(h1, now() - interval '20 seconds', ip, 't');
  assert jsonb_array_length(v->'points') = 0 and not (v->>'full')::boolean, 'L11 nothing new: ' || v;

  -- ---------------- back inside the start zone: hidden again
  execute 'set local role authenticated';
  perform public.sync_ride(jsonb_build_object('id', ride, 'status', 'recording', 'started_at', t0),
    jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 't', t0 + interval '500 s', 'lat', 12.9705, 'lng', 77.59, 'acc', 5, 'src', 'phone')));
  execute 'reset role';
  v := public.share_view(h1, now() - interval '20 seconds', ip, 't');
  assert jsonb_array_length(v->'points') = 0 and (v->>'hidden')::boolean, 'L12 hidden near the start: ' || v;
  v := public.share_view(h2, null, ip, 't');
  assert jsonb_array_length(v->'points') = 0, 'L13 latest place hidden too: ' || v;
  delete from public.ride_points where ride_id = ride and recorded_at = t0 + interval '500 s';

  -- ---------------- someone else can't stop or change it
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  perform public.stop_share(s1);
  begin
    perform public.save_share(s1, h3, null, 60, false, true, true, true);
  exception when others then null; end;
  execute 'reset role';
  assert public.share_view(h1, null, ip, 't') is not null and public.share_view(h3, null, ip, 't') is null, 'L14 not yours';

  -- ---------------- finished: the last 300 m go as well
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  perform public.sync_ride(jsonb_build_object('id', ride, 'status', 'finished', 'started_at', t0, 'ended_at', t0 + interval '400 s',
    'summary', jsonb_build_object('distance_m', 2109, 'moving_time_s', 380)), '[]'::jsonb);
  execute 'reset role';
  v := public.share_view(h1, now(), ip, 't');
  assert v->>'state' = 'finished' and (v->>'full')::boolean and jsonb_array_length(v->'points') = 14, 'L15 both ends hidden: ' || v;
  assert (v->'points'->13->>0)::numeric = 12.986, 'L16 last shown place: ' || (v->'points');
  v := public.share_view(h2, null, ip, 't');
  assert v->>'state' = 'finished' and not v ? 'points' and not v ? 'last_at', 'L17 over with the ride, no place: ' || v;
  alter table public.rides disable trigger rides_updated_at;
  update public.rides set updated_at = now() - interval '11 minutes' where id = ride;
  alter table public.rides enable trigger rides_updated_at;
  assert public.share_view(h2, null, ip, 't') is null, 'L18 gone ten minutes later';

  -- ---------------- stopped, expired, unknown: all the same answer
  execute 'set local role authenticated';
  perform public.save_share(s3, h3, ride, 60, false, true, true, true);
  perform public.stop_share(s1);
  execute 'reset role';
  assert public.share_view(h1, null, ip, 't') is null, 'L19 stopped';
  assert public.share_view(h3, null, ip, 't') is not null, 'L20 other link still works';
  update public.location_shares set created_at = now() - interval '2 hours', expires_at = now() - interval '1 hour' where id = s3;
  assert public.share_view(h3, null, ip, 't') is null, 'L21 expired';
  assert public.share_view(repeat('0', 64), null, ip, 't') is null and public.share_view('x', null, ip, 't') is null, 'L22 unknown';

  -- ---------------- log and limits
  select count(*) into n from public.share_access_logs where share_id = s1;
  assert n = 3, 'L23 one log line per page opened, got ' || n;
  begin
    for i in 1..61 loop v := public.share_view(h3, now(), ip, 't'); end loop;
    raise exception 'L24 FAILED: no limit per viewer';
  exception when sqlstate '53400' then null; end;

  delete from private.share_hits where key = 'ip:' || ip or key in ('link:' || h1, 'link:' || h2, 'link:' || h3, 'link:' || repeat('0', 64));
  delete from auth.users where id in (a, b);
  raise notice 'share smoke test: all passed';
end $$;
