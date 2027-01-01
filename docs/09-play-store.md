# 09 — Google Play release

How to get REPSI TRACK into Google Play, and what to answer in Play Console. Decisions behind it: ADR-020 (signing key), ADR-022 (record attempts), ADR-023 (account, blocking, battery).

## Before the first upload

In this order. The app calls server functions and links to pages that must exist first.

1. **Database:** done on 2026-12-19 (`supabase/migrations/20261219171126_account_and_blocking.sql`; `supabase/tests/account_smoke.sql` passed on the live database). Without it, Delete account, Block and Report fail.
2. **Website:** merge to `main`. Vercel then publishes `/privacy/`, `/terms/`, `/delete-account/` and `/.well-known/assetlinks.json`. Open all four.
3. **Mailbox:** create `support@repsi.app` and send it a test mail. It is in the app, the policy and the store listing, and deletion requests arrive there.
4. **Review account:** in Supabase → Authentication → Users → Add user: `playreview@repsi.app`, a long password, *Auto confirm* on. Only this address gets a password field in the app. Give the password to the stores only.
5. **Bundle:** `powershell -File tools/release/play.ps1 1.0.0` → `dist/repsi-track-1.0.0-play.aab`. Every upload needs a higher version.
   The build needs about 6 GB free on the drive and 6 GB of free memory; close Chrome and VS Code first. On a full drive it fails with strange cache errors. Don't move `app/build` to another drive with a link: the bundle then has no app code in it.

## Create the app

Play Console → Create app: name **REPSI TRACK**, English (India), App, Free.

**Account type.** A personal developer account created after 13 November 2023 must first run a closed test with at least 12 testers for 14 days in a row before it can apply for production. Organisation accounts need a D-U-N-S number. Check in Play Console which rule applies to you.

**Signing key: choose your own before the first upload.** Release → App signing → *use your own key* (from a Java keystore) and upload `repsi-track-release.jks` with Google's PEPK tool. Google's default is a new key of its own, and then:
- riders with the GitHub version can't update to the Play version without uninstalling, which deletes rides that aren't uploaded and all logs;
- Google sign-in shows no account sheet until Play's SHA-1 is added as another Android client in Google Cloud;
- invite links open the browser until Play's SHA-256 is added to `app/web/.well-known/assetlinks.json`.

If you did take Google's key, do the last two steps with the fingerprints from the App signing page.

## App content (Policy → App content)

| Form | Answer |
|---|---|
| Privacy policy | `https://track.repsi.app/privacy/` |
| Ads | No |
| App access | Restricted. "Enter playreview@repsi.app on the sign-in screen. A password field appears. No code is needed." + the password |
| Target audience | 18 and over |
| Content rating | Category: utility/other. Users interact: yes. Shares precise location with other users: yes. Everything else: no |
| News, government, financial features | No |
| Health apps | Activity and fitness. Health Connect, `READ_HEART_RATE`: "Shows the rider's average and maximum heart rate for one recorded ride, on that ride's page. Read on request, for the time of the ride only. Not stored, uploaded or shared." |
| Foreground service | Type *location*. "Records the route of a bike ride that the rider starts with a button and finishes with a button, with the screen off too. A notification shows the whole time. If it stops, part of the ride is missing." + video |
| Account deletion | In the app: Profile → Settings → Privacy → Delete account. Web: `https://track.repsi.app/delete-account/` |

The app doesn't ask for background location ("Allow all the time"), so that declaration isn't needed. It doesn't ask for `SEND_SMS` either: the SOS message opens the rider's SMS app (ADR-032).

**Video for the foreground service** (about 40 s, unlisted on YouTube, recorded on a real phone): open the app → Start ride → the location question → ride screen → lock the phone → the notification on the lock screen → unlock → Finish.

### Data safety

Encrypted in transit: yes. Users can ask for deletion: yes. Nothing is sold or used for ads. *Shared* means given to another company. Showing a place to the people the rider picks is the rider's own action, so it isn't "shared" in this form.

| Data | Collected | Optional | Purpose |
|---|---|---|---|
| Precise location | yes | no | App functionality |
| Name | yes | no | App functionality, account management |
| Email address | yes | no | Account management |
| User IDs | yes | no | App functionality, account management |
| Other info: weight, experience, type of bike | yes | yes | App functionality |
| Contacts: emergency contacts typed in | yes | yes | App functionality |
| Health info: heart rate | no, it stays on the phone | | |
| Approximate location: weather (rounded to about 11 km) | yes, not kept with the rider | yes | App functionality |
| Motion sensor: crash check | no, it stays on the phone | | |
| Fitness info: rides, distance, calories | yes | no | App functionality |
| Other info: battery level, while a live link shows it | yes, cleared when the ride ends | yes | App functionality |
| Other user content: group names, reports, road notes, signals to the group | yes | yes | App functionality, safety |

## Store listing

**Short description** (80 characters at most)

> Record your rides offline, share them live and ride with friends on one map.

**Full description**

> REPSI TRACK records your bike rides, even where there is no signal. Built for riders in India.
>
> RECORD WITHOUT SIGNAL
> Every point is saved on your phone first and uploads later. Distance, speed, climbing and your route, with the screen off too.
>
> LET HOME FOLLOW
> Send one link. Family sees your ride live in a browser, without an app or an account. Stop it whenever you like.
>
> RIDE TOGETHER
> Make a group, send the invite and see each other on the map while you ride.
>
> LONG RIDES AND RECORD ATTEMPTS
> A clock that never stops, a log for checkpoints, breaks and witnesses, and GPX, KML and CSV files with a time for every point. Ask the record organisation first whether it accepts recordings from a phone.
>
> YOUR PRIVACY
> Location is used only during a ride you start. The first and last 300 metres are hidden from live links. No ads. Delete your account in the app at any time.
>
> HEART RATE
> If your watch writes to Health Connect, see average and maximum heart rate for a ride.
>
> Recording with the screen off uses battery. Some phones stop apps in the background: allow unrestricted battery use for REPSI TRACK before a long ride.

After this version is on Play and the field tests pass, you can add:

> FOLLOW YOUR ROUTE
> See your planned route on the ride map, the km to go, and a warning when you leave it. Save the map before you go where there is no signal.
>
> SOS MESSAGE
> Hold SOS and your SMS app opens with your contacts and your place filled in. You press send.

Don't say that the app alerts anyone by itself, don't mention crash detection (a trial, ADR-032) and don't mention finding nearby riders (not built).

**Pictures:** icon `design/play/icon-512.png`, banner `design/play/feature-1024x500.png`, at least 2 phone screenshots (4 or more at 1080 px or wider is better). Take them on a real phone, without other people's names or a home address.

Category: Health & Fitness (or Maps & Navigation). Contact: `support@repsi.app`, `https://track.repsi.app`.

## Order of release

1. **Internal testing** (up to 100 people): install from Play on your own phone. Check sign-in with Google, a ride of an hour with the screen off, an invite link, and Delete account with a throwaway account.
2. **Closed testing:** the 12 testers for 14 days, if your account needs it. Good time for the field tests in docs/08, above all 1, 5 and 15.
3. **Production:** start with a share of riders, e.g. 20 %, and watch Play Console → Android vitals for crashes before going to everyone.

## Reports from riders

Read them in Supabase → Table editor → `reports` where `status = 'open'`, at least every few days; Google expects reports to be acted on. Set `status` to `closed` when done. To close an account for good, ban the user under Authentication → Users.

## Map

The main map (OpenFreeMap) allows commercial use and needs no key, but promises no uptime. Phones with Android 9 and older get map pictures instead: from CARTO if `MAP_TILES_KEY` is valid, otherwise from OpenStreetMap, whose servers are for light use only (ADR-009). Get a valid CARTO key before many such riders join.
