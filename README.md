# Zekra: Flutter app

The Flutter app for **Zekra** (ذكرى), our graduation project. Every memory is a star and every place is a
constellation: you save places, make memories there with photos, a note, a
date and a place, and fly through them as a living night sky.

The app talks to the Express backend in
[`Memory-Archive/memoryArchive-backend`](https://github.com/Memory-Archive/memoryArchive-backend)
(folder `backend-express-ts`). The design it follows is the interactive
prototype in [`Memory-Archive/ui-designs`](https://github.com/Memory-Archive/ui-designs).


**Contents:** [Quick start](#quick-start) · [Screens](#screens) ·
[First-time setup](#first-time-setup) · [Running against the real backend](#running-against-the-real-backend) ·
[Platform settings](#platform-settings-one-time) · [Mock mode](#mock-mode) ·
[Staying logged in](#staying-logged-in) · [Backend contract](#backend-contract) ·
[Still open](#still-open) · [Kept on the phone only](#kept-on-the-phone-only) ·
[The sky design](#the-sky-design) · [Folder structure](#folder-structure) ·
[Rules](#rules) · [Git workflow](#git-workflow)

## Quick start

```bash
flutter create . --project-name dawenha --platforms=android,ios,web   # once
flutter pub get
flutter run --dart-define=USE_MOCK=true    # fake data, no backend needed
```

Then do the [platform settings](#platform-settings-one-time) once, and see
[Running against the real backend](#running-against-the-real-backend).

## Screens

✅ means the backend route is implemented on `main`. Every screen also works
in [mock mode](#mock-mode).

| Screen | What it does | Backend route | Backend |
| --- | --- | --- | --- |
| Splash | Stars fly together to spell "zekra" (tap to scatter them). While the saved login is checked it says "Opening your sky…". Logged in: goes to Home by itself. Logged out: shows **Begin** (onboarding) and **I already have a sky** (log in) | `POST /auth/refresh` | ✅ |
| Onboarding | 3 playful steps: tap to light stars, connect a constellation, spin a galaxy. **Swipe** left / right between steps (or tap Next); playing is optional. Last step: Log in or Create my sky. Opens from the splash's Begin | none | |
| Log in | Every letter you type lights a star; shakes on a wrong password; a 429 shows a countdown | `POST /auth/login` | ✅ |
| Create account | A strong password draws a constellation; fields checked as you type; logs in afterwards | `POST /auth/signup` | ✅ |
| Forgot password | Sends the reset email ("a comet to your inbox") | `POST /auth/forgot-password` | ✅ |
| Reset password | Opened by the link in the email (`/reset-password?token=...`) | `POST /auth/reset-password` | ✅ |
| Home (sky) | Every memory is a star, grouped by place into constellations. Drag to fly, pinch to zoom, tap a place to fly inside it, **hold** anywhere to start a new memory or place. Drafts banner, "On this day" card (memories from today's date in earlier years), Then & Now card | `GET /memories?limit=100`, `GET /memories/on-this-day?date=` | ✅ |
| Timeline | Fly back through the years; year rail to jump; loads 20 at a time. **Search** by meaning ("that windy beach day"), with a year filter. If the AI service is down (503), it falls back to keyword matches on titles and notes and says so | `GET /memories?page=&limit=20`, `GET /memories/search`, fallback `GET /memories?q=` | ✅ |
| New memory | Up to 10 photos (gallery or camera), drag one in to make it the cover, **✦ Fill in from photo** reads the date and place from the photo, auto-saved draft, then **throw** the card into the sky to save | `POST /memories`, `POST /memories/:id/media`, `GET /places?lat&lng` | ✅ |
| Memory details | Photos spin like cards, date, place, note, tags, ☆ favourite. Shows a Then & Now card only when the place has one | `GET /memories/:id`, `POST`/`DELETE /memories/:id/favourite` | ✅ |
| Edit memory | Same form, filled in; add or remove photos, change the cover; **Hold to delete** (with Undo) | `PATCH /memories/:id`, `DELETE /memories/:id`, `/media/:id` | ✅ |
| Drafts | Kept **on the phone only**. Tap a draft for **Finish** / **Delete**, hold it to warm it, or flick it down to let it go. Deleting has a few seconds to Undo | none | |
| Places | Each saved place is a constellation on a carousel; swipe between them; search; All / Visited / Want to go; a **Map** button opens the Map. **✦ For you** shows "Stars to light next": places the AI picked from your places and memories. Tap a pick for why it was picked, + adds it to Want to go, rate it 1–5 stars | `GET /saved-places`, `GET /recommendations?limit=10`, `POST /recommendations/feedback` | ✅ |
| Map | Your saved places on an OpenStreetMap map (dark navy in Night sky). Each place is a glowing star pin (bright for Visited, dim for Want to go) with a memory count; tap one for a sheet with **View place**. Opens on your position if location is already allowed, else on Cairo | `GET /saved-places`, `GET /memories` (100 per page) | ✅ |
| Place details | The place's memories as an elastic constellation; ▶ Replay your story; + Memory here; ☆ favourite; **⟷ Then & now** only when the place has one | `GET /saved-places/:id`, `GET /memories?placeId=` | ✅ |
| Add / Edit place | A map with a star pin fixed in the middle: move the map to move the spot, and the label names what's under the pin. **Search** a place by name and the map flies there, or use **◎ Use my current location**; a full-screen view for fine-tuning. Want to go / Visited, note; Edit can delete the place | `GET /places?lat&lng`, `POST /places` (`provider: osm`), `POST`/`PATCH`/`DELETE /saved-places` | ✅ |
| Then & Now | Made **by the app**, like "On this day" in a gallery: the oldest and newest photo at a place, wiped with a slider. Only exists when the place has **2+ memories with photos from different days**. Nobody picks photos | `GET /memories?placeId=` (nothing saved) | ✅ |
| Profile | Your galaxy of memories (drag to spin), photo or initials, name, counters (memories · places · years), Favourites, Drafts, Edit profile | `GET /users/me`, `/memories`, `/saved-places` | ✅ |
| Edit profile | Display name, username (409 "taken" under the field), bio with counter, profile photo (gallery or camera, upload progress) | `PATCH /users/me`, `PUT /users/me/photo` | ✅ |
| Favourites | Starred memories and places on a turning gold ring | `GET /memories?favourite=true`, `GET /saved-places?favourite=true` | ✅ |
| Settings | Night / Day sky (dark / light), App lock, Privacy (default visibility for new memories), Account, Change password, Devices, **Delete account** (asks for your password, then clears this phone and logs out), Log out | `PATCH /users/me/password`, `DELETE /users/me`, `POST /auth/logout` | ✅ |
| Devices | Where you're logged in; This device first; sign out one, or all other devices | `GET /users/me/sessions`, `DELETE /users/me/sessions/:id` | ✅ |
| App lock | 4-digit PIN on this phone, asked on start and after 30 s in the background; **fingerprint / face** first if turned on, PIN pad as the fallback; "Forgot PIN?" logs out | none | |

Not in the app yet (semester 2): trips, friends and sharing,
notifications, AI chat. See [Still open](#still-open).

## First-time setup

This repo has the Dart code, tests and config, but **not** the `android/` and
`ios/` folders. Create them on your machine once:

```bash
# 1. Platform folders (keeps lib/, test/, web/ and pubspec.yaml as they are)
flutter create . --project-name dawenha --platforms=android,ios,web

# 2. Packages
flutter pub get

# 3. Run without a backend (fake data)
flutter run --dart-define=USE_MOCK=true
```

Then do the [platform settings](#platform-settings-one-time) below.

- **Why `dawenha`?** It's the code's package name (every `import 'package:dawenha/...'`
  uses it). The name people see is **Zekra**; set it in the platform
  settings. Don't rename the package: it would mean editing every import.
- **Old platform folders:** if yours were made with another name
  (`memories_archive`), delete `android/` and `ios/`, run step 1 again, and
  redo the platform settings.
- **Flutter 3.32 or newer** (Dart 3.8). There's **no code generation step**,
  so no `build_runner`.

### Packages

| Package | Used for |
| --- | --- |
| `flutter_bloc` | Cubits for every screen's state |
| `get_it` | Dependency injection (`lib/core/di/injection.dart`) |
| `go_router` | Routes and the login / app-lock redirects |
| `dio` | HTTP, with the auth interceptor |
| `flutter_secure_storage` | Tokens, cached user, app lock PIN hash |
| `shared_preferences` | Drafts and device settings |
| `image_picker` | Choosing photos and taking a photo |
| `exif` | Reading the date and GPS position saved inside a photo |
| `geolocator` | "Use my current location" on Add place, and where the maps open |
| `flutter_map`, `latlong2` | The Map screen and the location picker (OpenStreetMap tiles) |
| `crypto` | Hashing the app lock PIN before it's stored |
| `local_auth` | Fingerprint / face unlock on top of the app lock PIN |

### Fonts

The design's fonts ship with the app in `assets/fonts/`, so text looks right
without internet: Bricolage Grotesque, Space Grotesk, Fraunces, DM Sans and
Caveat, weights 400 to 800 (Caveat and Space Grotesk stop at 700). They are
declared under `flutter: fonts:` in `pubspec.yaml`; the family names are in
`lib/core/themes/app_fonts.dart`. Each folder keeps its `OFL.txt` license. To
use another weight, add its file from Google Fonts and list it in
`pubspec.yaml`.

Roboto and Noto Sans Arabic are bundled too, for the web build: without them
Flutter web downloads Roboto, and a font for any Arabic letters, from
fonts.gstatic.com. `web/flutter_bootstrap.js` loads CanvasKit from the app's
own `canvaskit/` folder instead of www.gstatic.com.

### Sample photos

`assets/images/` holds the sample photos for mock mode
(`sample_memory_1.jpeg` to `sample_memory_3.jpeg`). Real memories use the
photos people upload. After adding or renaming a file, stop the app and run it
again (hot reload doesn't pick up new assets).

## Running against the real backend

1. **Start the backend.** In `backend-express-ts`, put the team's `.env` in
   place (it points at our shared cloud MySQL database), then:
   ```bash
   npm install
   npm run dev
   ```
   The terminal should say `Connected to MySQL database "..."`. It listens on
   port **3000**.
2. **Run the app:**

| Where the app runs | Command | API address it uses |
| --- | --- | --- |
| Chrome (web) | `flutter run -d chrome --web-port 8080` | `http://localhost:3000` |
| Android emulator | `flutter run` | `http://10.0.2.2:3000` |
| iOS simulator | `flutter run` | `http://localhost:3000` |
| Real phone on the same Wi-Fi | `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:3000` | Your computer's IP (`ipconfig` on Windows) |

Use **port 8080 on web**: the backend's password reset emails link to
`http://localhost:8080/#/reset-password` by default (`PASSWORD_RESET_URL`
in the backend's `.env`).

The app never connects to the database itself. It only calls the backend's
API, and the backend reads and writes the database.

## Platform settings (one time)

Do these after `flutter create`. They live in folders that aren't in git, so
**every teammate does them once on their own machine**.

### Android: `android/app/src/main/AndroidManifest.xml`

```xml
<!-- above <application> -->
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<!-- reading the GPS position inside photos -->
<uses-permission android:name="android.permission.ACCESS_MEDIA_LOCATION"/>

<!-- the name under the app icon; http:// to a local backend (development only) -->
<application android:label="Zekra" android:usesCleartextTraffic="true" ...>
```

### Android: fingerprint / face unlock

Without this, the fingerprint prompt never opens and the app quietly uses
only the PIN. From the project root:

```bash
dart run tool/setup_android_biometrics.dart
flutter clean
flutter pub get
```

The script does three things (do them by hand if it says it couldn't):

1. `MainActivity.kt` extends `FlutterFragmentActivity` instead of `FlutterActivity`:
   ```kotlin
   import io.flutter.embedding.android.FlutterFragmentActivity

   class MainActivity : FlutterFragmentActivity()
   ```
2. `AndroidManifest.xml`, above `<application>`:
   `<uses-permission android:name="android.permission.USE_BIOMETRIC"/>`
3. `android/app/build.gradle.kts`: `minSdk = maxOf(flutter.minSdkVersion, 24)`

**To test it:** use a real phone with a fingerprint or face set up in the
phone's settings (emulators usually have none). In the app: Settings → App
lock → set a PIN → turn on fingerprint / face. Send the app to the background
for 30 seconds and come back: the system prompt opens, and the PIN pad is the
fallback.

### iOS: `ios/Runner/Info.plist`, inside the main `<dict>`

```xml
<key>CFBundleDisplayName</key>
<string>Zekra</string>
<key>NSAppTransportSecurity</key>
<dict><key>NSAllowsLocalNetworking</key><true/></dict>
<key>NSPhotoLibraryUsageDescription</key>
<string>Add photos to your memories.</string>
<key>NSCameraUsageDescription</key>
<string>Take a photo for a memory.</string>
<key>NSLocationWhenInUseUsageDescription</key>
<string>Save the place you're at.</string>
<key>NSFaceIDUsageDescription</key>
<string>Unlock Zekra with Face ID.</string>
```

(If `CFBundleDisplayName` is already there, change its value instead of adding
it twice.) For building for iPhone without a Mac, see the project doc
`planning/ios-deployment-plan.md`.

### Web

Nothing to do: the tab title and app name are already Zekra (`web/`). In
development the backend accepts browser requests from any `localhost` port;
other addresses must be listed in `CORS_ORIGIN` in the backend's `.env`.

## Mock mode

`flutter run --dart-define=USE_MOCK=true` swaps every remote data source for a
fake one that behaves like the backend, including its error bodies. Changes
last until the app restarts.

| Try this | What happens |
| --- | --- |
| Log in with any email and password | Logs in |
| Log in with `wrong@example.com` | Wrong email or password (401) |
| Sign up with `taken@example.com` | "Already registered" under the email field (409) |
| Forgot password with any email | Succeeds |
| Forgot password with `soon@example.com` / `limit@example.com` | "Not available yet" (501) / "too many requests" (429) |
| Reset password with token `expired`, `used` or `invalid` | The link doesn't work (400) |
| Edit profile with username `taken` | "Username is already taken" under the field (409) |
| Change password or Delete account with password `wrong` | "Your password is incorrect" under the field (401) |

Sample data: memories *Corniche at sunset*, *Mum's birthday dinner*, *Last
summer swim*, *Dahab with the cousins* and *Back at the Blue Hole*; places
*Blue Hole*, *Alexandria Corniche* and *Siwa Oasis*. Blue Hole has memories
years apart, so it shows **Then & Now**.

## Staying logged in

When you log in, the tokens and the user are saved in secure storage. On the
next launch the splash calls `POST /auth/refresh` with the saved refresh
token:

- **Success:** saves the new tokens and opens Home.
- **Server unreachable:** opens Home with the saved user; tokens refresh on
  the first request once the server is back.
- **Token rejected:** shows the splash's Begin / I already have a sky.

When an access token expires (after 15 minutes) the backend answers 401. The
`AuthInterceptor` refreshes once and repeats the request. It's a queued
interceptor, so several requests failing at once cause only **one** refresh.
That matters: the backend logs you out everywhere if an old refresh token is
used twice.

The user is refreshed from `GET /users/me` whenever Profile opens.

## Backend contract

| Topic | What the app does |
| --- | --- |
| Base URL | `http://<host>:3000`, **no `/api` prefix**; paths start at `/`. All paths are in `lib/core/constants/api_endpoints.dart` |
| Success body | `{ "message", "data" }`; the app reads `data` |
| Lists | `data: { items, meta: { page, limit, total, totalPages } }`; `limit` is 1–100 |
| Error body | `{ "message", "details": [{ "location", "path", "message" }] }`; each `path` becomes an error under that field |
| Auth header | `Authorization: Bearer <accessToken>` on everything except `/auth/...` |
| 501 | Shown as "coming soon", never a crash |
| 429 | Log in and Create account show the server's message with a countdown (from `Retry-After` or `RateLimit-Reset`, else 1 minute) and keep the button off until it ends |
| Users | `GET /users/me` → `data: { user, counts }`. `PATCH /users/me` takes only `username`, `displayName` and `bio` (null clears a field). A taken username → 409 "Username is already taken" |
| Password | 8–128 characters. Changing it sends `{ currentPassword, newPassword }`; the new one must be different |
| Profile photo | `PUT /users/me/photo`, multipart, field `photo`; `DELETE /users/me/photo` removes it |
| Places | Places are **shared by everyone** (`/places`, find-or-create). Your own list is **saved places** (`/saved-places`): `status` is `planned` ("Want to go") or `visited`, plus `notes` (up to 2000 characters) and `isFavourite`. A place's name and position can't be edited; only the saved place's status and note can |
| Two ids | A memory's `placeId` is a **places** id. Place details and Then & Now routes use the **saved place** id. To go from a memory to its place, the app looks the saved place up in `GET /saved-places` |
| Nearby | `GET /places?lat=&lng=&radiusKm=1` (nearest first) turns a photo's GPS position into a place |
| Map places | Searching by name uses `GET /places/lookup` and naming the spot under the pin uses `GET /places/reverse`. The backend answers from places already saved and from Photon (free OpenStreetMap search, no key). If a backend doesn't have these routes, the app asks Photon (`photon.komoot.io`) directly. A new place is sent to `POST /places` with `provider: osm` and the OSM id, so the backend reuses it when someone else adds the same place. Map tiles come from `tile.openstreetmap.org`, with the OSM credit on every map |
| AI picks | `GET /recommendations?limit=10` lists the picks; `POST /recommendations/feedback` sends a 1–5 star rating. The backend asks the AI service; 503 means it's down, and the section says so |
| Memories | `title` 1–200, `description` up to 10 000, `memoryDate` `YYYY-MM-DD`, `memoryTime` `HH:MM:SS` or null, `placeId`, `isFavourite`, `visibility` (`private` or `friends`; New memory sends the default from Settings → Privacy, Edit doesn't send it) |
| Memory list | `GET /memories?sort=newest|oldest`, plus `placeId`, `from`, `to`, `q` (search), `favourite`, `tagId`, `visibility` |
| Memory photos | `POST /memories/:id/media`, multipart, one `photo` field per file, `isCover=true` for the cover. `PUT /media/:id/cover` changes the cover, `DELETE /media/:id` removes one. Responses carry the photo URLs (`media[].secureUrl`) |
| Sessions | `GET /users/me/sessions` gives `id`, `deviceName`, `userAgent`, `ipAddress`, `createdAt`, optional `lastActiveAt` and `isCurrent` (without it, the app finds this device from the access token's `sid`). "Sign out all other devices" calls `DELETE /users/me/sessions/:id` once per other session |

## Still open

1. **Backend routes still 501** (all semester 2, the app doesn't call them):
   friends, notifications, comments, reactions, collections and invitations,
   reminders, media comparisons, activity logs.
2. **AI.** Semantic memory search (Timeline) and place picks (Places → ✦ For
   you) run in their own service,
   [`Memory-Archive/memoryArchive-ai`](https://github.com/Memory-Archive/memoryArchive-ai),
   called by the backend's `GET /memories/search` and `GET /recommendations`.
   AI chat is semester 2.
3. **Then & Now isn't saved.** It's made again from the memories each time,
   so `/media-comparisons` isn't needed.
4. **Map tiles and place search need internet.** Tiles come straight
   from OpenStreetMap. Place search goes through our backend, which asks Photon.

## Kept on the phone only

No database change for any of these.

| What | Where | Why |
| --- | --- | --- |
| Drafts | shared preferences (`memories.drafts`) | Agreed for semester 1: no `is_draft` column |
| App lock on/off and PIN | shared preferences (`security.app_lock_enabled`) and secure storage (`security.app_lock_pin_hash`, salted SHA-256) | The PIN never leaves the phone |
| Fingerprint / face unlock on/off | shared preferences (`security.biometric_unlock_enabled`) | The fingerprint itself never leaves the phone's system prompt |
| Default visibility for new memories | shared preferences (`privacy.default_memory_visibility`) | Device setting; each memory's own `visibility` is saved on the server |
| Night / Day sky | shared preferences (`app.theme_mode`) | Device setting |
| Onboarding seen | shared preferences (`app.onboarding_seen`) | Device setting |
| Photo date and place | read on the phone (EXIF) | Only fills in the form |
| Tokens and cached user | secure storage (`auth.*`) | See [Staying logged in](#staying-logged-in) |

## The sky design

Every screen is drawn on a living night sky, ported from the prototype in
`ui-designs`. The shared pieces are in `lib/core/sky/`:

| File | What it is |
| --- | --- |
| `sky_scene.dart` | The star field behind every screen (twinkling stars that drift with your finger, sparks, ripples, warp and fall) and `SkyController`, which each screen drives |
| `sky_page.dart` | A screen on the sky: the scene, the screen's own canvas layers, its widgets and the bottom nav. Plus `SkyTopBar` |
| `sky_widgets.dart` | Buttons (`SkyButton`, `GhostButton`), fields, chips, `SkyHeading` (the two-colour titles), `GlassCard`, `Rise` (fade-up animation), toasts |
| `sky_theme.dart` | Colours and fonts (`Sky`), Night and Day tokens (`SkyTokens.of(context)`), the 390 × 844 design frame |
| `ghost_finger.dart` | The "ghost finger" that shows the next gesture after a few quiet seconds |
| `sky_images.dart` | Loads photos so canvas layers can draw them |

Palette: background `#060914`, mint `#6EF0C2`, glow `#2FE0A0`, text
`#E8F4EF`, muted `#8FA6A0`. Positions in a screen are written in the
prototype's 390 × 844 frame and scaled with `sky.at(x, y)`, so numbers can be
copied straight from the prototype.

## Folder structure

```
lib/
  main.dart, app.dart          theme switching, app lock on background / resume
  core/
    constants/   env, API endpoints, storage keys, strings, asset paths
    di/          get_it registrations (the composition root)
    helpers/     date formatting, form status
    map/         AppMap (the one map widget, Night / Day tiles), map settings, start position, place search (backend, Photon as fallback)
    media/       PickedPhoto + PhotoPicker (image_picker), PhotoMetadata (EXIF)
    networking/  Dio, auth interceptor, ApiResult, ApiError, safeApiCall, Paged, JWT, JSON helpers
    preferences/ ThemeController (night / day / system), privacy preferences
    routing/     route paths and go_router with the login and app-lock redirects
    security/    AppLockService (PIN, lock on resume), biometric unlock
    session/     AppUser and SessionManager
    sky/         the sky design (see above)
    storage/     TokenStorage (secure storage)
    themes/      Material theme (light + dark) behind the sky screens
    validation/  validators with the backend's input rules
    widgets/     bottom nav, images, text field, photo views
  features/
    auth/        log in, create account, forgot / reset password
    splash/      splash and session check
    onboarding/  the three intro steps
    home/        the home sky
    map/         the Map screen (saved places as star pins)
    ai_recommendations/  "Stars to light next" (AI place picks) on the Places tab
    memories/    memories API + drafts store; New / Edit memory, Memory details
    timeline/    Timeline
    places/      places + saved places API; Places, Place details, Add / Edit place, Then & Now
    profile/     /users/me; Profile, Edit profile, Favourites, Drafts
    sessions/    Devices (active sessions)
    settings/    Settings, app lock set-up and lock screen
tool/
  setup_android_biometrics.dart   one-time Android setup for fingerprint / face
test/
  unit tests per feature, and smoke/ (every screen renders with mock data)
```

Each feature has up to three layers:

```
features/<feature>/
  presentation/  screens/, widgets/, cubit/
  domain/        entities/, repositories/ (abstract)
  data/          models/ (DTOs), data_sources/ (remote + mock), repositories/ (impl), local/
```

## Rules

1. **presentation → domain.** Screens and cubits use entities and repository
   interfaces, never DTOs, data sources or Dio.
2. **data → domain.** The data layer implements the repository interfaces.
3. **One Dio** for the whole app, from get_it.
4. **Repositories never throw.** Every call goes through `safeApiCall` and
   returns `ApiResult<T>`.
5. **Screens never navigate after log in, log out or lock.** The router's
   redirect moves the user.
6. **Sky colours come from `Sky` and `SkyTokens.of(context)`**, so Night and
   Day sky both work.
7. **Navigate with `AppRoutes`**, never string literals.
8. **Every list has loading, empty, error and "coming soon" states.**
9. **Follow the prototype.** New screens start from `ui-designs`; reuse
   `lib/core/sky/` instead of new one-off widgets.
10. **Semester 2 stays out:** trips, friends and sharing, notifications, AI
    chat.
11. **Every map is an `AppMap`** (`lib/core/map/`), so tiles, credit and
    Night / Day colours stay the same everywhere.
12. **Security:** tokens and the PIN hash only in secure storage; headers and
    bodies are never logged; `/auth/` requests aren't logged at all.

## Checks

Run both before every push:

```bash
flutter analyze
flutter test
```

`test/smoke/screens_smoke_test.dart` opens every screen with mock data and
fails if one throws.

## Git workflow

- Never push straight to `main`. Make a branch per task, named after the Jira
  ticket when there is one: `feature/DAW-53-then-now`, `fix/drafts-delete`.
- Before starting: `git checkout main && git pull`, then
  `git checkout -b <branch>`.
- Push the branch and open a pull request into `main`. Run the
  [checks](#checks) first.
- No force pushes.