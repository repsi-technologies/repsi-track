#!/usr/bin/env bash
# Writes app/env/prod.json for release builds from public CI env values, and
# app/web/app-version.txt so the web app can offer "Reload" after a deploy.
# VERSION is set by the release workflow; Vercel builds fall back to the commit.
set -euo pipefail
APP_VERSION="${VERSION:-}"
DISTRIBUTION="github"
if [ -z "$APP_VERSION" ]; then
  DISTRIBUTION="web"
  if [ -n "${VERCEL_GIT_COMMIT_SHA:-}" ]; then
    APP_VERSION="web-${VERCEL_GIT_COMMIT_SHA:0:7}"
  fi
fi
cat > env/prod.json <<JSON
{
  "FLAVOR": "prod",
  "APP_VERSION": "${APP_VERSION:-dev}",
  "DISTRIBUTION": "${DISTRIBUTION}",
  "SUPABASE_URL": "${SUPABASE_URL}",
  "SUPABASE_PUBLISHABLE_KEY": "${SUPABASE_PUBLISHABLE_KEY}",
  "MAP_TILES_KEY": "${MAP_TILES_KEY:-}"
}
JSON
printf '%s\n' "${APP_VERSION:-dev}" > web/app-version.txt
echo "env/prod.json written (flavor=prod, version=${APP_VERSION:-dev}, distribution=${DISTRIBUTION})"
