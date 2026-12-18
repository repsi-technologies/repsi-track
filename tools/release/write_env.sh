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

# CARTO answers a key it doesn't accept with "API KEY REQUIRED" pictures and a
# normal 200, which would ship a broken map. So a key is used only if it returns
# real map: two different places must give two different pictures. Otherwise the
# build goes without a key and the app shows OpenStreetMap (ADR-009).
MAP_KEY="$(printf '%s' "${MAP_TILES_KEY:-}" | tr -d '[:space:]')"
# The website sends its address with each request; installed apps send none.
MAP_REFERER=""
if [ "$DISTRIBUTION" = "web" ]; then MAP_REFERER="https://track.repsi.app/"; fi
carto_tile() {
  curl -fsS --retry 2 --max-time 20 ${MAP_REFERER:+-e "$MAP_REFERER"} \
    --get --data-urlencode "key=$MAP_KEY" \
    "https://basemaps.cartocdn.com/rastertiles/dark_all/$1.png" | cksum
}
map_key_works() {
  local bengaluru mumbai
  bengaluru="$(carto_tile 14/11725/7596)" || return 1
  mumbai="$(carto_tile 14/11509/7307)" || return 1
  [ "$bengaluru" != "$mumbai" ]
}
MAP_SOURCE="OpenStreetMap (no key set)"
if [ -n "$MAP_KEY" ]; then
  if map_key_works; then
    MAP_SOURCE="CARTO"
  else
    MAP_KEY=""
    MAP_SOURCE="OpenStreetMap (CARTO did not accept MAP_TILES_KEY)"
    # "::warning" shows the message on the GitHub Actions summary page.
    echo "${GITHUB_ACTIONS:+::warning title=Map key not accepted::}CARTO did not accept MAP_TILES_KEY, so this build uses OpenStreetMap. Get a Basemaps key at carto.com/basemaps/apikey."
  fi
fi

cat > env/prod.json <<JSON
{
  "FLAVOR": "prod",
  "APP_VERSION": "${APP_VERSION:-dev}",
  "DISTRIBUTION": "${DISTRIBUTION}",
  "SUPABASE_URL": "${SUPABASE_URL}",
  "SUPABASE_PUBLISHABLE_KEY": "${SUPABASE_PUBLISHABLE_KEY}",
  "MAP_TILES_KEY": "${MAP_KEY}"
}
JSON
printf '%s\n' "${APP_VERSION:-dev}" > web/app-version.txt
echo "env/prod.json written (flavor=prod, version=${APP_VERSION:-dev}, distribution=${DISTRIBUTION}, map=${MAP_SOURCE})"
