#!/usr/bin/env bash
# Writes app/env/prod.json for release builds from public CI env values.
set -euo pipefail
cat > env/prod.json <<JSON
{
  "FLAVOR": "prod",
  "SUPABASE_URL": "${SUPABASE_URL}",
  "SUPABASE_PUBLISHABLE_KEY": "${SUPABASE_PUBLISHABLE_KEY}"
}
JSON
echo "env/prod.json written (flavor=prod)"
