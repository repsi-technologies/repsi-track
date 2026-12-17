# REPSI TRACK

Cycling ride tracker with offline-first GPS, live share links and route-based group discovery.
Design docs: [`docs/`](docs). Contributor/agent rules: [`CLAUDE.md`](CLAUDE.md).

## Releases and web

- Web app: https://repsi-track.vercel.app (Vercel, auto-deploys from `main`; `track.repsi.app` once DNS is set).
- Downloads: GitHub Releases. To release, run `powershell -File tools/release/release.ps1 0.1.2` (or GitHub → Actions → release → Run workflow → `0.1.2`). Each platform's file is attached as soon as its build finishes: Android/Linux/web in ~5 min, Windows ~6 min, macOS/iOS when a macOS runner is free.
- Version name comes from the tag and the build number from the run number, so `pubspec.yaml` needs no bump. Release notes: `docs/releases/<tag>.md` (the script drafts it from the commit log if missing).
- Details and signing status: `docs/07-decisions.md` ADR-012.

## Prerequisites

- Flutter stable 3.47+ (`flutter doctor`)
- Android Studio / SDK (Android), Xcode on macOS (iOS)
- Docker Desktop + Supabase CLI for the local backend (`npx supabase …` works without a global install)

## Run the app

```powershell
cd app
flutter pub get
dart run build_runner build --delete-conflicting-outputs
copy env\example.json env\dev.json   # then fill in the values
flutter run --dart-define-from-file=env/dev.json
```

Without `env/dev.json` the app starts and shows a "Backend not configured" screen.

## Local backend

```powershell
npx supabase start     # needs Docker running
npx supabase status    # copy API URL + publishable key into app/env/dev.json
```

On the Android emulator use `http://10.0.2.2:54321` as the URL; on a physical phone use your PC's LAN IP.

## Checks

```powershell
cd app
dart format lib test
flutter analyze
flutter test
```

CI runs the same steps on every push and pull request (`.github/workflows/app.yml`).
