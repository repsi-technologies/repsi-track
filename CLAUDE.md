# REPSI TRACK — project instructions for Claude

Cycling ride tracker with offline-first GPS, live share links and route-based group discovery.
Flutter app (Android + iOS) + Supabase backend (Postgres/PostGIS, Auth, Realtime, Edge Functions).

Design docs live in `docs/` — read the relevant one before changing a module:
`01-requirements` · `02-architecture` · `03-database` · `04-tracking-and-sync` · `05-group-discovery` · `06-api` · `07-decisions` · `08-testing-and-roadmap` · `09-play-store`.
If code and docs disagree, flag it; update the doc in the same change that alters the design.

## Layout

```
app/                Flutter app (feature-first, clean architecture)
  lib/core/         config, DI providers, logging, errors, theme, shared widgets
  lib/features/<f>/ presentation/ application/ domain/ data/
supabase/
  migrations/       SQL migrations (only way to change the schema)
  functions/        Edge Functions (Deno/TypeScript)
  seed.sql          dev-only seed data
app/web/sqlite3.wasm, drift_worker.js   local database in the browser; must match pubspec.lock (ADR-024)
app/web/live/       public live page (static, no app install), published with the web app at /live/
app/web/c/          public page that checks a ride certificate, at /c/ (ADR-038)
tools/gpx-replay/   multi-rider simulator for discovery testing
docs/
```

## Commands

```
cd app && flutter run --dart-define-from-file=env/dev.json          # env/dev.json from env/example.json (gitignored)
cd app && dart format lib test && flutter analyze && flutter test
cd app && dart run build_runner build --delete-conflicting-outputs   # drift / riverpod / freezed codegen
supabase start | supabase db reset | supabase test db                 # local backend, pgTAP tests
# .github/workflows/server.yml — runs all supabase/tests on a throwaway Supabase at every push that changes supabase/
# supabase/tests/rls_smoke.sql — RLS smoke test (DO block, cleans up after itself); run after any policy change
# supabase/tests/account_smoke.sql — deleting an account, blocking, reporting; run after any change to groups or foreign keys
# supabase/tests/ride_extras_smoke.sql — road notes, certificates, arrival on live links, group signals; run after changing those, sync_ride or share_view
# supabase/tests/group_live_smoke.sql — same for the live group map; run after changing sync_ride, group_live or the Realtime policy
supabase functions serve <name>
```

Run format + analyze + the relevant tests before calling any task done.

## Conventions

- State: Riverpod 3 (manual `Provider`/`Notifier` today; `@riverpod` codegen allowed). Models: plain classes or `freezed`. Local DB: Drift.
- UI: dark-only REPSI theme (`core/theme`, ADR-017) — black, white and photos; flame orange only for what is live or current, never green; reuse `core/widgets`. Sample data only via `previewDataProvider` (dev flavor).
- Dependency direction: presentation → application → domain ← data. Domain has no Flutter/Supabase imports.
- Widgets hold no business logic; they read providers and call application-layer controllers.
- All location input goes through the `LocationProvider` interface (`features/tracking/domain`). Phone GPS, GPX replay and future REPSI hardware are implementations.
- Timestamps: UTC everywhere, `timestamptz` in Postgres. IDs: UUIDv7 generated on the client for rides and points.
- New package → check it supports current Flutter stable, Android + iOS, and is maintained; note it in `docs/07-decisions.md`.

## Non-negotiable rules

- GPS recording never depends on network. Every accepted point is written to Drift first; upload is a separate, retryable step.
- Uploads are idempotent: `on conflict (id) do nothing`. Never delete a local point until the server has acknowledged it.
- The `anon` role never reads location tables. Public share links go through the `share-view` Edge Function, which checks token hash, expiry and revocation.
- Never ship the service-role key in the app or web page. RLS is enabled on every table in `public`.
- Discovery is opt-in; non-members only ever see coarse info (approx. distance, first name). Auto-join is a second, separate opt-in (off by default, needs discovery on, and the joined group must allow it); the rider is told and can leave in one tap (ADR-015).
- Privacy zones: the first/last ~300 m of a ride are hidden from share links and other riders.
- A member who goes silent is marked `offline`, not removed; removal only after the inactivity timeout.
- No SIM detection or SIM switching. Network module = online/offline, wifi/cellular, last sync, pending count.
- Mock/replay location providers are allowed in dev and tests only (dev flavor), never as production behaviour.
- Don't claim a feature works until it has been run; background tracking must be verified on a real device.

## When a platform blocks something

Say so plainly, cite the restriction (Android FGS rules, iOS background modes, Play/App Store policy) and propose the supported alternative.
