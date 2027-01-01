#!/usr/bin/env bash
# Runs every *_smoke.sql against $DB and reports all failures, not just the
# first. Each file cleans up after itself; a failed one rolls back.
set -u
cd "$(dirname "$0")"
failed=0
for f in *_smoke.sql; do
  if out=$(psql "$DB" -X -q -v ON_ERROR_STOP=1 -f "$f" 2>&1); then
    echo "ok      $f"
  else
    failed=1
    echo "FAILED  $f"; echo "$out"
    msg=$(echo "$out" | tail -n 20 | sed 's/%/%25/g' | sed ':a;N;$!ba;s/\n/%0A/g')
    echo "::error file=supabase/tests/$f,title=$f::$msg"
  fi
done
exit $failed
