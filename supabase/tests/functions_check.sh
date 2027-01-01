#!/usr/bin/env bash
# Asks the two public Edge Functions the way the web pages do: no sign-in, no
# key. For a throwaway local database only: it leaves a test rider behind.
set -u
api=${API:-http://127.0.0.1:54321}/functions/v1
case "$DB" in *127.0.0.1*|*localhost*) ;; *) echo "local database only"; exit 1 ;; esac
failed=0

expect() { # name, function, body, status, text the answer must contain
  local out status
  out=$(curl -s -m 60 -w $'\n%{http_code}' -X POST -H 'Content-Type: text/plain' --data-raw "$3" "$api/$2")
  status=${out##*$'\n'}
  if [ "$status" = "$4" ] && [[ "$out" == *"$5"* ]]; then
    echo "ok      $1"
  else
    failed=1
    echo "FAILED  $1: $out"
    echo "::error title=$1::wanted $4 with '$5', got $(echo "$out" | head -c 800 | tr '\n' ' ')"
  fi
}

psql "$DB" -X -q -v ON_ERROR_STOP=1 <<'SQL' || { echo "::error title=functions_check::could not add the test ride"; exit 1; }
insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('11111111-1111-4111-8111-111111111111', '00000000-0000-0000-0000-000000000000', 'authenticated',
        'authenticated', 'rider@functionstest.invalid', '{"display_name":"Asha Rao"}', now(), now());
insert into public.rides (id, user_id, status, started_at, ended_at)
values ('22222222-2222-4222-8222-222222222222', '11111111-1111-4111-8111-111111111111', 'finished',
        now() - interval '3 hours', now() - interval '1 hour');
insert into public.ride_certificates (ride_id, user_id, code, rider_name, title, facts, show_route, route)
values ('22222222-2222-4222-8222-222222222222', '11111111-1111-4111-8111-111111111111', '7K3M9QWX2BT0',
        'Asha Rao', 'Morning ride', '{"distance_m": 42000}', true, 'SRID=4326;LINESTRING(77.5 13, 77.6 13.1)');
insert into public.location_shares (id, user_id, ride_id, token_hash, show_name, show_speed, show_route, ends_with_ride, expires_at)
values (gen_random_uuid(), '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222',
        extensions.digest(repeat('A', 43), 'sha256'), true, true, true, false, now() + interval '1 hour');
SQL

expect 'certificate: real code'            certificate-view '{"code":"7K3M9QWX2BT0"}'   200 '"name":"Asha Rao"'
expect 'certificate: has the route'        certificate-view '{"code":"7K3M9QWX2BT0"}'   200 '"route":[[13'
expect 'certificate: typed by hand'        certificate-view '{"code":"7k3m-9qwx-2bto"}' 200 '"distance_m":42000'
expect 'certificate: unknown code'         certificate-view '{"code":"7K3M9QWX2BT1"}'   404 'unknown'
expect 'certificate: not a code'           certificate-view '{"code":"hello"}'          404 'unknown'
expect 'certificate: not JSON'             certificate-view 'hello'                     400 'bad_request'
expect 'live link: real link'              share-view "{\"token\":\"$(printf 'A%.0s' {1..43})\"}" 200 '"state":"finished"'
expect 'live link: unknown link'           share-view "{\"token\":\"$(printf 'B%.0s' {1..43})\"}" 404 'unavailable'
exit $failed
