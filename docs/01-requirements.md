# 01 — Requirements and V1 scope

## Product goal

Make cycling safer and more social: record rides reliably (even offline), let people follow a rider live via a link, and let riders on the same road find each other and ride as a group.

Three pillars define V1. Everything else is secondary.

1. **Reliable tracking** — background GPS, offline storage, crash-safe recovery, duplicate-free sync.
2. **Groups** — invite-code groups plus route-based discovery *suggestions*.
3. **Live sharing** — revocable, expiring public link viewable in a browser.

## Scope

| In V1 (must) | V1.1 (if time) | Later |
|---|---|---|
| Google + email-OTP sign-in | Phone OTP (needs SMS provider + DLT) | Friends / follows / feed |
| Profile: name, photo, experience, bike type, optional weight | GPX export (done, with KML and log book: ADR-022) | Leaderboards, challenges, badges |
| Emergency contacts (max 5) | Auto-pause (done) | Group chat |
| Permission onboarding incl. per-OEM battery guidance | Voice announcements (built, ADR-031) | Crash detection (trial built, off by default, ADR-032) |
| Start / pause / resume / finish / discard ride | Route deviation warning (built, ADR-030) | Group split / reunion detection |
| Live dashboard: distance, speed (cur/avg/max), duration, elevation, GPS + network + battery status strip | Long-stop / inactivity alert (built, ADR-032) | ~~Auto-join~~ — pulled into V1 as an opt-in (ADR-015) |
| Background tracking (Android FGS, iOS background location) | Weekly / monthly stats | Admin dashboard |
| Offline storage + automatic idempotent sync | Ride notes | Offline maps (built for journeys, ADR-034) |
| Ride recovery after app kill / reboot | | REPSI hardware provider |
| Ride summary + history list + route map | | |
| Share link: create, expire, revoke, public web page | | |
| Groups: create, invite code/link, join, leave, live member map, online/offline status, member count | | |
| Discovery: opt-in, server-side matching, suggestion + manual accept | | |
| SOS: message with location to emergency contacts, through the rider's own SMS app (ADR-032) | | |
| Privacy settings + privacy zones | | |

**Removed from scope:** dual-SIM detection / SIM-switching, separate network-status screen (replaced by status strip + a details bottom sheet).

## Functional requirements (V1)

### Auth & profile
- FR-1 Sign in with Google or email OTP (Supabase Auth). Session persists; sign-out clears local caches except unsynced ride data.
- FR-2 First sign-in creates a `profiles` row; onboarding collects display name, experience, bike type; weight optional (used for calories only).
- FR-3 User manages up to 5 emergency contacts (name, phone in E.164, optional email).

### Permissions onboarding
- FR-4 Explain then request: location (precise), notifications, background behaviour.
  - Android: `ACCESS_FINE_LOCATION` → foreground service with type `location`. `ACCESS_BACKGROUND_LOCATION` is **not** required because tracking runs in a visible FGS started from the foreground.
  - iOS: "When In Use" + `allowsBackgroundLocationUpdates` (blue pill). Do not request "Always".
- FR-5 Detect manufacturer (Xiaomi, Oppo, Vivo, Realme, OnePlus, Samsung, Huawei) and show tailored battery-optimisation steps; offer `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` intent where policy allows.

### Ride
- FR-6 Pre-flight checks before start: location permission, location services on, GPS fix with accuracy ≤ 30 m (or user chooses "start anyway"), no other active ride, battery level (warn < 15 %). Network is *not* a precondition.
- FR-7 Ride lifecycle: `recording ⇄ paused → finished | discarded`. One active ride per user per device.
- FR-8 Each accepted point stored locally within 1 s of receipt.
- FR-9 Live metrics update at ≥ 1 Hz while UI visible.
- FR-10 On app restart with an active ride in Drift, resume tracking automatically (Android: FGS restarted; iOS: resume on relaunch) and show a "ride recovered" banner.
- FR-11 Finish computes summary (distance, moving time, elapsed time, avg/max speed, elevation gain/loss, calories estimate) locally, then syncs.
- FR-11a After Finish the rider is asked to name the ride (empty field with a hint). Skipping still saves it, as "Untitled ride"; it can be named or renamed later from the summary (pencil) or the history (hold a ride). The app never invents a name (ADR-025).
- FR-11b Bike garage: a rider adds bikes (type, brand, model, nickname, own photo or the built-in drawing), marks one as default, sees the km on each. The start screen picks the default and can change it; the summary shows and can change a ride's bike. Owner only (ADR-026).
- FR-11c Journeys: the rider picks a start and destination (place search), sees up to three cycling routes with the most ridden one marked, picks an arrival date, and optionally a group. The journey shows the route, km ridden and to go, km a day needed, days left, pace, milestones (10–100 %) with a line of encouragement, and each group member's km (ADR-027).
- FR-11d Popular routes: an anonymous map layer of where REPSI riders ride most, from riders who opt in (off by default); never the hidden start/finish, only cells with ≥ 3 different riders (ADR-027).
- FR-11e Garmin: a rider imports a FIT file from Garmin Connect or the watch; it becomes a ride like a recorded one and is named by the rider. *Connect Garmin* (finished activities sent by Garmin) shows *Coming soon* until Garmin approves REPSI; nothing from Garmin is live (ADR-028). GPX files and Garmin's zip work too.
- FR-11f Samsung Health: a rider imports a GPX file exported from Samsung Health; heart rate comes through Health Connect. Nothing is automatic or live (ADR-029).
- FR-11g Follow a route: a rider picks a journey before Start (or *Ride this route* on the journey). The live map shows the planned line and the km to go; off the route the app says so and gives the distance back to it. No turn-by-turn directions (ADR-030).
- FR-11h Spoken updates: distance, time and average every 1, 5 or 10 km, km to go, and leaving or rejoining the route. Off by default; uses the phone's own voice (ADR-031).
- FR-11i Bike service: per bike, km since the chain was oiled, brakes, chain wear, tyres and full service, with distances the rider can change or switch off. What is due shows in the garage and on the start screen (ADR-033).
- FR-11j Wind and weather: on tap, the start screen shows wind (head, tail, cross), temperature and rain for the next hours, along the route when one is picked (ADR-035).
- FR-11k Offline map: the map around a journey's route can be saved on the phone and is used during a ride without internet. Not on the website (ADR-034).
- FR-11l Will I make it? While following a route: arrival time, and a warning when the phone's battery or the daylight won't last that long, with the km where it ends. Worked out on the phone (ADR-036).
- FR-11m Road notes: two taps mark dogs, a broken road, drinking water or a puncture shop. Riders coming that way later hear it about 300 m before, also without internet, never with a name, and can say whether it is still there (ADR-037).
- FR-11n Certificate: for a finished, fully uploaded ride the server freezes distance, times and gaps and gives a code and QR code that anyone can check on the website. It doesn't prove who rode, and says so (ADR-038).
- FR-11o Spoken warnings (on by default, one switch): road notes, group signals, battery and daylight.

### Sync & network
- FR-12 Status strip shows: GPS accuracy bucket, online/offline, wifi/cellular, pending points, last successful sync.
- FR-13 Points upload in batches when online; retries with backoff; never duplicate server rows.
- FR-14 Live position published every 4 s while online and someone can see it (live link, or a group with another member riding or looking); every 30 s otherwise.

### Sharing
- FR-15 Create share link for the active ride with expiry (1 h / 4 h / until ride ends / 24 h) and visible fields (name, speed, route).
- FR-16 Public page shows latest position, last-updated age, travelled route (privacy-zone trimmed) without app install.
- FR-17 Revoke instantly; revoked/expired links show "no longer available" and reveal nothing.
- FR-18 Each view logged (`share_access_logs`), rate-limited.
- FR-18a A live link can also show the arrival time and the phone's battery (a switch per link). At the finish the rider can tell people with the link that they reached safely; it shows for 12 hours without a place (ADR-039).

### Groups
- FR-19 Create a group (name) → get invite code (8 chars) + invite link. Opening the link never joins by itself.
- FR-20 Join by code/link; leave at any time; creator is leader; leader can transfer.
- FR-21 Group screen: live map of members, each member's status (`active` / `paused` / `offline` / `finished`), last-updated age, straight-line distance from you. The live ride screen shows the other riders on its map too.
- FR-22 Member with no update for 60 s → `offline`, last place kept for 2 h. Never removed for being silent (ADR-021).
- FR-23 Group closes when its last member leaves, so it can be used again for the next ride.
- FR-23a Signals: a member sends "puncture", "wait for me", "taking a break" or "all good" with one tap; members who are recording a ride hear it, with the screen off too (ADR-040).

### Discovery
- FR-24 Discovery is off by default; toggled per user and per ride.
- FR-25 Server matches opted-in active riders (see doc 05) and pushes a suggestion: "2 riders heading your way, ~200 m away". No precise positions before acceptance.
- FR-26 Suggestion becomes a group only when ≥ 2 riders accept (or a rider accepts joining an existing group whose members opted in to accept newcomers).

### Safety
- FR-27 SOS button (hold 2 s) → opens the phone's SMS app with all emergency contacts, the place and, during a ride, a 24 h live link filled in; the rider presses send. *Call 112* and another way to send the message sit next to it. Contacts are kept on the phone, so it works without internet. The app sends nothing by itself and says so (ADR-032).
- FR-27a Long stop: after 20 minutes without moving (10, 20, 30, 60 or off) the app asks "All OK?". Nobody else is told.
- FR-27b Crash check (trial, off by default): after a hard knock while riding and 30 s without moving, the phone asks "Are you OK?"; with no answer in 30 s it asks people nearby for help, out loud. It calls and messages nobody.
- FR-28 Warnings: battery < 15 %, GPS lost > 30 s, network lost > 2 min (live sharing paused).

## Non-functional requirements

| ID | Requirement | Target |
|---|---|---|
| NFR-1 | Data loss | 0 accepted points lost across offline periods, app kill, reboot |
| NFR-2 | Battery | ≤ 8 %/hour on a mid-range Android with screen off while recording |
| NFR-3 | Mobile data | ≤ 3 MB/hour while live sharing |
| NFR-4 | Live latency | Viewer sees position ≤ 10 s old when rider online |
| NFR-5 | Distance accuracy | Within 3 % of a reference device on a 10 km route |
| NFR-6 | Privacy | Precise location visible only to self, group members, valid share-link viewers, SOS contacts |
| NFR-7 | Security | RLS on every table; no service key on clients; tokens ≥ 128-bit, stored hashed |
| NFR-8 | Scale (V1) | 500 concurrent riders on Supabase Pro without degradation |
| NFR-9 | Platforms | Android 8.0+ (API 26), iOS 15+ |
| NFR-10 | Accessibility | Ride-screen controls ≥ 64 dp, high contrast, usable with gloves |
