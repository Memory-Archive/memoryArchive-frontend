# Dawenha: Flutter app (semester 1)

The Flutter client for Dawenha. It talks to the Express backend
(`Memory-Archive/memoryArchive-backend`, folder `backend-express-ts`).

Every screen in the "Dawenha — App Screens" designs is built. Each screen calls
the real backend route for its data. Where the backend route isn't finished
yet (it answers **501**), the screen shows a "coming soon" note instead of an
error. It starts working on its own once the backend team finishes that route.

Checked against the backend's `main` branch at **`3b8ad19`** (merge of PR #8,
`api/user`, 27 Nov 2026). Two unmerged branches were also read, so the app
already matches them: `api/memories` (list memories) and `api/saved-places`.

## Screens

| Screen | What works | Backend route | Backend status on `main` |
| --- | --- | --- | --- |
| Splash | Checks the saved login and opens Home if you're still logged in | `POST /auth/refresh` | ✅ working |
| Onboarding | 3 swipeable pages, first launch only | none | |
| Log in / Create account | Fields checked as you type; create account logs in afterwards | `POST /auth/login`, `/auth/signup` | ✅ working |
| Forgot password | Sends the request; shows "not available yet" on 501 | `POST /auth/forgot-password` | ⏳ 501 |
| Home | Greeting, unfinished-drafts banner, recent memories | `GET /memories?limit=3` | ⏳ 501 (built on `api/memories`) |
| Timeline | Memories grouped by month, year chips, loads 20 at a time as you scroll | `GET /memories?page=&limit=` | ⏳ 501 (built on `api/memories`) |
| New memory | Empty state, up to 10 photos (gallery or camera), cover, **reads date and place from the photo**, place picker, auto-saved draft | `POST /memories`, `GET /places?lat&lng` | ⏳ 501 / ✅ |
| Memory details | Photo pager, date and time, place, note, tags, ☆ favourite | `GET /memories/:id`, `PATCH` | ⏳ 501 |
| Edit memory | Same form, filled in; Delete | `PATCH /memories/:id`, `DELETE` | ⏳ 501 |
| Drafts | Kept **on the phone only**; Continue / Delete draft | none (shared preferences) | |
| Places | Search, All / Visited / Want to visit with counts | `GET /saved-places` | ⏳ 501 (built on `api/saved-places`) |
| Place details | Address, coordinates, note, memories here, Add a memory here, Then & Now, ☆ | `GET /saved-places/:id`, `GET /memories?placeId=` | ⏳ 501 |
| Add place | Name, address, **Use current** location, status, note | `POST /places` ✅ then `POST /saved-places` ⏳ | partly |
| Edit place | Status and note; Delete place | `PATCH /saved-places/:id`, `DELETE` | ⏳ 501 |
| Then & Now | Pick two photos of the same spot; dates read from the photos | `/media-comparisons` (not called yet) | ⏳ 501 |
| Profile | Name, @username, bio, memories · places · years, Favourites / Drafts tiles, memory grid | `GET /users/me` ✅, totals from `/memories` and `/saved-places` | partly |
| Edit profile | Display name, username (409 "taken" shown under the field), bio with counter | `PATCH /users/me` | ✅ working |
| Profile photo (DAW-133) | Camera button on Edit profile: gallery or camera, instant preview, upload progress ring, error + Try again; photo shows on Profile | `PUT /users/me/photo` (multipart, field `photo`) | ⏳ DAW-69 (shows "coming soon" until it's merged) |
| Favourites | Memories and Places tabs | `GET /memories?favourite=true`, `GET /saved-places?favourite=true` | ⏳ |
| Settings | Change password, Appearance (light / dark / system), App lock, About, **Log out** | `PATCH /users/me/password` ⏳, `POST /auth/logout` ✅ | partly |
| Devices (Settings) | Active sessions with device and last active; **This device** first; sign out one, or **Sign out all other devices** | `GET /users/me/sessions`, `DELETE /users/me/sessions/:id` | ⏳ 501 (DAW-36) |
| App lock | 4-digit PIN on this phone, asked on start and after 30 s in the background; "Forgot PIN?" logs out | none (secure storage) | |
| Settings | Change password, Appearance (light / dark / system), App lock (PIN + **fingerprint / face**), **Privacy** (default visibility for new memories), About, **Log out** | `PATCH /users/me/password` ⏳, `POST /auth/logout` ✅ | partly |
| App lock | 4-digit PIN on this phone, asked on start and after 30 s in the background; "Forgot PIN?" logs out. With fingerprint / face on, the system prompt opens first and the PIN pad is the fallback | none (secure storage) | |
| Dark mode | Settings → Appearance; saved on the phone | none | |
| Semantic chat (DAW-88) | Opened from Home (**✦ Ask**). Question and answer bubbles, memories used as cards that open Memory details, typing dots, 3 example questions, "AI is not available right now" on 503. History kept in memory only | `POST /ai/chat` | ❌ not on the backend yet |
| Suggested for you (DAW-88) | On the Places tab under the filters: scrolling cards (name, area, reason), **+ Want to visit** saves it and the card leaves, 1–5 stars send feedback, Hide / Show | `GET /ai/places/recommendations`, `POST /saved-places`, `POST /ai/places/recommendations/feedback` | ❌ not on the backend yet (`/recommendations` is 501) |

## First-time setup

This folder has the Dart code, tests and config. Create the platform folders
on your machine once:

```bash
# 1. Platform folders (keeps lib/, test/ and pubspec.yaml as they are)
flutter create . --project-name dawenha --platforms=android,ios,web

# 2. Packages
flutter pub get

# 3. Run without a backend (fake data)
flutter run --dart-define=USE_MOCK=true
```

If you already created the platform folders with the old name
(`memories_archive`), delete the `android/`, `ios/` and `web/` folders and run
step 1 again. Then add the settings below again.

You need Flutter 3.32 or newer (Dart 3.8). There's **no code generation step**,
so `build_runner` isn't needed.

### New packages

| Package | Used for |
| --- | --- |
| `image_picker` | Choosing photos and taking a photo (New memory, Then & Now) |
| `exif` | Reading the date and GPS position saved inside a photo |
| `geolocator` | "Use current" on Add place |
| `crypto` | Hashing the app lock PIN before it's stored |
| `local_auth` | Fingerprint / face unlock on top of the app lock PIN |

### Photos

Put your photos in `assets/images/` with the names listed in
`assets/images/README.md`. Until you do, the app shows grey placeholder boxes
with the file name, so it still runs.

## Running against the real backend

1. Start the backend: MySQL with `memory_archive` imported, then `npm run dev`
   in `backend-express-ts`. The terminal should say
   `Connected to MySQL database "memory_archive"`.
2. Run the app:

| Where the app runs | Command | API address it uses |
| --- | --- | --- |
| Chrome (web) | `flutter run -d chrome --web-port 5000` | `http://localhost:3000` |
| Android emulator | `flutter run` | `http://10.0.2.2:3000` |
| iOS simulator | `flutter run` | `http://localhost:3000` |
| Real phone on the same Wi-Fi | `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:3000` | Your computer's IP |

The app never connects to MySQL itself. It only calls the backend's API, and
the backend reads and writes the database.

### Platform settings (one time, after `flutter create`)

**Web:** the backend accepts browser requests only from `CORS_ORIGIN`. In the
backend's `.env`, set it to the address the app runs on, then restart the
backend:

```env
CORS_ORIGIN=http://localhost:5000
```

**Android:** `android/app/src/main/AndroidManifest.xml`

```xml
<!-- above <application> -->
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<!-- reading the GPS position inside photos -->
<uses-permission android:name="android.permission.ACCESS_MEDIA_LOCATION"/>

<!-- local backend over http:// (development only) -->
<application android:usesCleartextTraffic="true" ...>
```

**Android, fingerprint / face unlock (`local_auth`):** run this once after
`flutter create`, from the project root:

```bash
dart run tool/setup_android_biometrics.dart
```

It does these three things (do them by hand if it says it couldn't):

1. `MainActivity.kt` extends `FlutterFragmentActivity` instead of `FlutterActivity`:
   ```kotlin
   import io.flutter.embedding.android.FlutterFragmentActivity

   class MainActivity : FlutterFragmentActivity()
   ```
2. `AndroidManifest.xml`, above `<application>`:
   `<uses-permission android:name="android.permission.USE_BIOMETRIC"/>`
3. `android/app/build.gradle.kts`: `minSdk = maxOf(flutter.minSdkVersion, 24)`

Then `flutter clean && flutter pub get`. Without step 1 the fingerprint
prompt never opens (the PIN pad still works).

**iOS:** `ios/Runner/Info.plist`, inside the main `<dict>`

```xml
<key>NSAppTransportSecurity</key>
<dict><key>NSAllowsLocalNetworking</key><true/></dict>
<key>NSPhotoLibraryUsageDescription</key>
<string>Add photos to your memories.</string>
<key>NSCameraUsageDescription</key>
<string>Take a photo for a memory.</string>
<key>NSLocationWhenInUseUsageDescription</key>
<string>Save the place you're at.</string>
<key>NSFaceIDUsageDescription</key>
<string>Unlock Dawenha with Face ID.</string>
```

## Staying logged in

When you log in, the tokens and user are saved in secure storage. On the next
launch, the splash screen calls `POST /auth/refresh` with the saved refresh
token:

- **Success:** it saves the new tokens and opens Home.
- **Server unreachable:** it opens Home with the saved user and refreshes later.
- **Token rejected:** it shows Log in.

When an access token expires (after 15 minutes), the backend answers 401. The
`AuthInterceptor` then refreshes once and repeats the request. It's a queued
interceptor, so several requests failing at the same time cause only one
refresh. That matters because the backend logs you out everywhere if an old
refresh token is used twice.

The user is refreshed from `GET /users/me` whenever Profile opens.

## Backend contract

| Topic | What the app does |
| --- | --- |
| Base URL | `http://<host>:3000`, **no `/api` prefix**; paths start at `/` |
| Success body | `{ "message", "data" }`; the app reads `data` |
| Lists | `data: { items, meta: { page, limit, total, totalPages } }`; `limit` is 1–100 |
| Error body | `{ "message", "details": [{ "location", "path", "message" }] }`; each `path` becomes a field error under that field |
| Auth header | `Authorization: Bearer <accessToken>` on everything except `/auth/...` |
| 501 | "Coming soon", never a crash |
| 429 | Log in and Create account show the server's message with a countdown (from `Retry-After` or `RateLimit-Reset`, else 1 minute) and keep the button off until it ends |
| Users | `GET /users/me` → `data: { user, counts }`. `PATCH /users/me` takes only `username`, `displayName` and `bio` (null clears a field). A taken username returns 409 "Username is already taken" |
| Password | 8–128 characters; changing it needs `{ currentPassword, newPassword }`, and the new one must be different |
| Places | Places are **shared by everyone** (`/places`, find-or-create). Your own list is **saved places** (`/saved-places`): `status` is `planned` ("Want to visit") or `visited`, plus `notes` (up to 2000 characters) and `isFavourite`. A place's name and position can't be edited; only the saved place's status and note can |
| Nearby | `GET /places?lat=&lng=&radiusKm=1` (nearest first) turns a photo's GPS into a place |
| Memories | `title` 1–200, `description` up to 10 000, `memoryDate` `YYYY-MM-DD`, `memoryTime` `HH:MM:SS` or null, `placeId` (a **places** id, not a saved place id). `isFavourite` and `visibility` (`private` or `friends`; New memory sends the default from Settings → Privacy, Edit doesn't send it) |
| Sort | `GET /memories?sort=newest|oldest`; also `placeId`, `from`, `to`, `q` |

All paths are in `lib/core/constants/api_endpoints.dart`.

### Still open with the backend

These are written in the app already and start working when the backend is
done:

1. **Memories** (`/memories`): every handler answers 501 on `main`. The list is
   built on `api/memories`; create, get, update and delete are still to do.
2. **Saved places** (`/saved-places`): 501 on `main`, all built on
   `api/saved-places`.
3. **Favourites filters:** `?favourite=true` on `/memories` (planned) and
   `/saved-places` (on the branch). `PATCH /memories/:id` must also accept
   `isFavourite`; the current validator doesn't list it.
4. **Photo upload:** `/memories/:id/media` only takes metadata (`storageKey`,
   size...) and answers 501. There's no route that receives the file, and no
   photo URL in responses. Until there is, the app keeps photos on the phone:
   a memory saves without them, and the app says so.
5. **Change password** (`PATCH /users/me/password`): 501.
5b. **Sessions** (DAW-36): `GET /users/me/sessions` and `DELETE /users/me/sessions/:id` answer 501. The app reads `id`, `deviceName`, `userAgent`, `ipAddress`, `createdAt`, optional `lastActiveAt` and `isCurrent`. Without `isCurrent` it finds this device from the access token's `sid`. "Sign out all other devices" calls the DELETE once per other session (no bulk route needed). Rate limiting on `/auth/login` and `/auth/signup` should answer 429 with `Retry-After`.
6. **On This Day** (`GET /memories/on-this-day`): planned route. The app
   doesn't call it yet; see `getOnThisDay()` in the memories repository.
7. **Then & Now** (`/media-comparisons`): 501. It needs uploaded photos too.
8. **Profile photos:** there's no column for them yet.

## Kept on the phone only (no database change)

| What | Where | Why |
| --- | --- | --- |
| Drafts | shared preferences (`memories.drafts`) | Agreed for semester 1: no `is_draft` column |
| App lock PIN | secure storage, salted SHA-256 | Never sent to the server |
| Fingerprint / face unlock on/off | shared preferences (`security.biometric_unlock_enabled`) | The fingerprint itself never leaves the phone's system prompt |
| Default visibility for new memories | shared preferences (`privacy.default_memory_visibility`) | Device setting; each memory's own `visibility` is saved on the server |
| Appearance | shared preferences (`app.theme_mode`) | Device setting |
| Photo date and place | read on the phone (EXIF) | Only fills the form |

## Mock mode

`flutter run --dart-define=USE_MOCK=true` uses fake data sources that behave
like the backend, including its error bodies:

- Any email and password logs in, except `wrong@example.com`.
- Signing up with `taken@example.com` shows "already registered".
- There are sample memories (Corniche at sunset, Mum's birthday dinner, Last
  summer swim, Dahab with the cousins) and places (Blue Hole, Alexandria
  Corniche, Siwa Oasis). Adding, editing, starring and deleting all work until
  the app restarts.
- Setting your username to `taken` in Edit profile shows the 409 under the field.

## Checks

```bash
flutter analyze
flutter test
```

## Folder structure

```
lib/
  main.dart, app.dart          theme switching, app lock on background/resume
  core/
    constants/   env, API endpoints, storage keys, strings, asset paths
    di/          get_it registrations (the composition root)
    helpers/     date formatting, form status
    media/       PickedPhoto + PhotoPicker (image_picker), PhotoMetadata (EXIF)
    networking/  Dio, auth interceptor, ApiResult, ApiError, safeApiCall, Paged, JSON helpers
    preferences/ ThemeController (light / dark / system)
    routing/     route paths and go_router with the login and app-lock redirects
    security/    AppLockService (PIN, lock on resume)
    session/     AppUser and SessionManager
    storage/     TokenStorage (secure storage)
    themes/      colours, AppPalette (light + dark), text styles, spacing, ThemeData
    validation/  validators with the backend's input rules
    widgets/     buttons, fields, photos, bottom bar, headers, state views
  features/
    auth/        log in, create account, forgot password
    splash/      splash and session check
    onboarding/  the three intro pages
    home/        Home
    memories/    memories API + drafts store; New/Edit memory, Memory details
    timeline/    Timeline
    places/      places + saved places API; Places, Place details, Add/Edit place, Then & Now, place picker
    profile/     /users/me; Profile, Edit profile, Favourites, Drafts
    settings/    Settings, change password, app lock set-up and lock screen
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
6. **Colours that change in dark mode come from `context.palette`.** Fixed
   brand colours come from `AppColors`.
7. **Navigate with `AppRoutes`**, never string literals.
8. **Every list has loading, empty, error and "coming soon" states.**
9. **No rounded corners on photos**, as in the designs.
10. **Semester 2 stays out:** map view, trips, friends and sharing,
    notifications, AI screens, privacy settings.
11. **Security:** tokens and the PIN hash are kept only in secure storage;
    headers and bodies are never logged; `/auth/` requests aren't logged at
    all.
