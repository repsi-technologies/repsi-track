#!/usr/bin/env bash
# Writes app/env/prod.json for release builds from public CI env values.
# VERSION is set by the release workflow; Vercel builds fall back to the commit.
set -euo pipefail
APP_VERSION="${VERSION:-}"
if [ -z "$APP_VERSION" ] && [ -n "${VERCEL_GIT_COMMIT_SHA:-}" ]; then
  APP_VERSION="web-${VERCEL_GIT_COMMIT_SHA:0:7}"
fi
cat > env/prod.json <<JSON
{
  "FLAVOR": "prod",
  "APP_VERSION": "${APP_VERSION:-dev}",
  "SUPABASE_URL": "${SUPABASE_URL}",
  "SUPABASE_PUBLISHABLE_KEY": "${SUPABASE_PUBLISHABLE_KEY}"
}
JSON
echo "env/prod.json written (flavor=prod, version=${APP_VERSION:-dev})"
