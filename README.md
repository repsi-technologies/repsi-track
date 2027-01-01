# REPSI TRACK

Cycling ride tracker with offline-first GPS, live share links and route-based group discovery.
Design docs: [`docs/`](docs). Contributor/agent rules: [`CLAUDE.md`](CLAUDE.md).

## Releases and web

- Web app: https://repsi-track.vercel.app (Vercel, auto-deploys from `main`; `track.repsi.app` once DNS is set).
- Downloads: GitHub Releases. To release, run `powershell -File tools/release/release.ps1 0.1.2` (or GitHub → Actions → release → Run workflow → `0.1.2`). Each platform's file is attached as soon as its build finishes: Android/Linux/web in ~5 min, Windows ~6 min. iOS and macOS are not released.
- Version name comes from the tag and the build number from the run number, so `pubspec.yaml` needs no bump. Release notes: `docs/releases/<tag>.md` (the script drafts it from the commit log if missing).
- Details and signing status: `docs/07-decisions.md` ADR-012 and ADR-020.

### Releasing on Google Play

`powershell -File tools/release/play.ps1 1.0.0` builds the signed `dist/repsi-track-1.0.0-play.aab`. What to upload, declare and answer: [`docs/09-play-store.md`](docs/09-play-store.md).

### A test app for your own phone

Push to the branch `test-app`, or GitHub → Actions → test-app → Run workflow. The signed APK is under *Artifacts* on the run's page for 14 days (in a zip, GitHub sign-in needed). It installs over a released app, rides stay, and nobody is offered it as an update.

### Releasing: the Android signing key

Every APK must be signed with the same key. Otherwise Android refuses to update the installed app, and Google sign-in doesn't recognise it. The key is **not** in this repository.

- The owner keeps `repsi-track-release.jks` and `key.properties` in `~/repsi-keys`, with a backup somewhere else. If the key is lost, every rider has to uninstall the app once.
- Two repository secrets (GitHub → Settings → Secrets and variables → Actions) let the release job sign: `ANDROID_KEYSTORE_BASE64` (the `.jks` file as base64) and `ANDROID_KEYSTORE_PASSWORD` (`storePassword` in `key.properties`). Without them the Android build stops and says which one is wrong.
- Once they are right, retry only the APK of a release, from that release's code: `git tag retry-v0.1.7`, then `git push origin retry-v0.1.7`. The tag can be deleted afterwards.
- Google sign-in needs an **Android** OAuth client in the same Google Cloud project as the web client: package `app.repsi.repsi_track`, SHA-1 `DD:FE:5D:1A:43:1B:DF:BF:DA:BD:E0:BA:1F:28:B7:D4:3E:51:AC:74`.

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
