# CMC Citizen App: Implementation Guide

App id `com.eimsky.dumpster` (Android and iOS) · Flutter · Version of this guide: 2026-12-12

> **Status of this guide (12 Dec 2026).** The app is built and restyled to the **CMC One design system** (`CMC One.pdf`: grey page, off-white cards, dark ink, one lime hero card per screen). Sections 4, 7 and 8 describe that system as implemented. Checked on this date: `dart format .`, `flutter analyze` (no issues), `flutter test` (29 tests pass), and a debug build on an Android 11 emulator (1080 x 2400) with every tab, the report flow, the reminders sheet, Profile, the design gallery and all five home states plus "no live signal" opened by hand, with no errors in the device log. **Not checked:** iOS (this machine's Xcode install is incomplete and CocoaPods is missing, so `flutter build ios` does not run), a physical device, a release build after the restyle (the last release build, 22.8 MB, predates it), profile-mode frame timings, notification delivery, the camera and location permission flows, text scale 1.3 and above, and screen-reader behaviour. **Added 13 Dec 2026 (section 4.8):** dark and high-contrast themes, the Pastel colour style, the app's own text-size stops, map styles, the profile picture, My details, My addresses, Accessibility and Alerts & settings screens; checked with `flutter analyze` (no issues), `flutter test` (41 pass) and by hand on the same emulator. **Added 13 Dec 2026 (section 4.9):** splash, the first-launch tour, Log in and Create account, with a sample sign-in service (no server). **Not built from the design system:** the CMC One logo, illustrations and banners (their files were not supplied). The design system's Mapbox tiles are not used, by decision: every map is OpenStreetMap (16 Dec 2026). Section 11 lists these.

## Contents

1. [Overview and screen map](#1-overview-and-screen-map)
2. [Setup](#2-setup)
3. [Architecture](#3-architecture)
4. [Design system](#4-design-system)
5. [Data](#5-data)
6. [How-to recipes](#6-how-to-recipes)
7. [Motion](#7-motion)
8. [Assets](#8-assets)
9. [Testing and performance](#9-testing-and-performance)
10. [Release](#10-release)
11. [Known gaps and assumptions](#11-known-gaps-and-assumptions)
12. [Build phases and acceptance checks](#12-build-phases-and-acceptance-checks)

---

## 1. Overview and screen map

The app lets citizens of Colombo Municipal Council (CMC) District 1 follow household waste collection: today's status, the truck's progress road by road, the weekly schedule, reminders, missed-collection reports and council alerts.

A clickable HTML prototype defines the product. The Flutter app matches its layout, copy, colours, states and behaviour, with four deliberate changes:

| Prototype | App |
|---|---|
| Bricolage Grotesque + Public Sans | Poppins by default (bundled, four weights); Profile > Font also offers Inter, Roboto, DM Sans, Geist (bundled) and SF Pro (Apple's system font, iPhone only) |
| Hand-drawn SVG icons | Lucide (`lucide_icons_flutter`) through one registry |
| Sample roads typed into the page | Real survey data through a build step and repositories |
| CSS transitions, blurred sticky header | One motion system (section 7); the header scrolls with the page |

Priorities, in order: **speed** (interactive home under 2 s cold on mid-range Android, no dropped frames), **readability** (one answer per screen, WCAG AA, text scaling to 1.3x), **data-driven structure** (thin screens; content and states come from typed data and config).

### Screen map

```
/home ─────────┐
/track         │  four tabs in a StatefulShellRoute, floating BottomTabs,
/schedule      │  fade and rise, each visited tab kept alive
/profile ──────┘
/alerts         pushed from the bell at the top of Home
/report         pushed from Profile > Report an issue (and from Home's My reports card)
/report/new     full-screen flow, slides up, no tab bar  (?topic=<id>)
Reminders sheet modal bottom sheet, opened from Home, Track, Schedule, Alerts, Profile
Address search  opened from Profile > Change address
```

| Screen | Route | What it answers | States |
|---|---|---|---|
| Home | `/home` | "Is my waste being collected today, and when?" | scheduled, approaching, completed, delayed, cancelled, no collection today; loading, error |
| Track | `/track` | "Where is the truck?" | live, stale GPS (offline), no trip today; sheet at peek / half / full |
| Schedule | `/schedule` | "What goes out on which day?" | selected day with collection, day without collection, holiday change, past day / today status chip |
| Report | `/report` (pushed from Profile) | "Something went wrong" | landing with topics and My reports; empty My reports |
| Report flow | `/report/new` | Three steps: details, review, confirmation | photo: none / uploading / attached; location: default / moved |
| Alerts | `/alerts` (pushed from Home's bell) | "What has the council told me?" | grouped by day, unread / read, empty |
| Reminders | sheet | "When should the app nudge me?" | each of four rows off / on (chips visible only when on) |
| Profile | `/profile` (tab) | 132 px picture with a camera badge, name and mobile, then four titled cards: Account (My details, Report an issue), Garbage collection (Collection address, Truck is near switch, Routes & timetables, Alert preferences), App (Language, Appearance, Colour style, Font, Map style, Saved map, Accessibility, Privacy policy, Help and support), Developer options (one row, Developer tools, in demo builds), Log out | address verified; unsurveyed road selected |
| Profile sub-screens | `/profile/details`, `/profile/addresses` (+ `/edit?id=`), `/profile/accessibility`, `/profile/alerts`, `/profile/address`, `/profile/developer`, `/profile/gallery` | My details (read-only), saved addresses list and form, accessibility options, Alerts & settings, collection road search, Developer tools (collection state, No live signal, Fast forward, Restart trip; sample reports and profiles, Delete all reports; Replay the tour, Design gallery), design gallery | no saved addresses; 10 saved (Add hidden) |

### Screenshots

Every screen, state and popup, captured on a Samsung Galaxy S20 5G over USB (SM-G981N, Android 13, 1080 x 2400) from a release build of 22 Dec 2026, in English, Sinhala and Tamil, each in light and dark mode: `docs/screenshots/<language>/<theme>/<screen>.webp` (maps once, in `en/light`). **Open `docs/index.html`** (also the GitHub Pages site, served from `/docs`) for all of them on phone frames, with a language and light/dark switch; tap a screen for both looks and its note. `docs/screenshots/board.json` holds the words, `tool/screens_board.html` the page. `docs/index-old.html` is the earlier board, kept for reference.

`docs/tour.html` ("Try the app" on the board) plays the same pictures as a step-by-step tour of a citizen using the app: tap or swipe the marked place on the phone. Its steps are the JSON block in that file; `at` is the place to tap in % of the screen. Check those places when a button moves on a retaken screen.

To capture them again: `tool/screens.sh <device> <folder> [--dart-define=ONLY=home,track] [--dart-define=LANGS=en,si,ta] [--dart-define=MAPWAIT=45]`, then `python3 tool/screens_export.py <folder>`, then `python3 tool/screens_board.py docs/index.html`. The run is `integration_test/screens_test.dart`, built in release as an app of its own (`com.eimsky.dumpster.shots`), so the installed app and its data are left alone. It sets the app's clock (`clockProvider`, through `bootstrap(overrides:)`) for each state of a collection day, and asks `tool/screens_capture.py` on the computer for each picture (adb, over a socket), so nothing is taken too early. Pictures already in `<folder>` are not taken again, so a run that was cut short goes on when started again; `MAPWAIT` adds seconds before each map picture on a slow connection. On a Samsung phone the status bar clock is hidden during the run (it shows the real time, not the app's) and put back after. `notif-shade` and `notif-lock` are taken only when named in `ONLY`: other apps' notifications are in them. `python3 tool/screens_board.py --embed <file>` writes a single self-contained page to share.

| Home | Track, trip sheet | Schedule |
|---|---|---|
| ![Home](screenshots/en/light/home.webp) | ![Track trip sheet](screenshots/en/light/track-sheet.webp) | ![Schedule](screenshots/en/light/schedule.webp) |

| Report | Alerts | Profile |
|---|---|---|
| ![Report](screenshots/en/light/report.webp) | ![Alerts](screenshots/en/light/alerts.webp) | ![Profile](screenshots/en/light/profile.webp) |

| Home, dark | App tour | Home, Sinhala | Home, Tamil |
|---|---|---|---|
| ![Home dark](screenshots/en/dark/home.webp) | ![App tour](screenshots/en/light/apptour-home.webp) | ![Home Sinhala](screenshots/si/light/home.webp) | ![Home Tamil](screenshots/ta/light/home.webp) |

---

## 2. Setup

### Before you start: folder layout

The build plan assumes this layout. **As of 2026-12-12 the working folder does not match it yet**: the raw data and prototype sit loose at the top level, and `reference/` and `tool/` do not exist. Fix this first.

| Expected path | Currently | Action |
|---|---|---|
| `data/cmc-combined.json` | `./cmc-combined.json` | Move into `data/` |
| `reference/cmc-app.dc.html` | Only the bundled `CMC Citizen App - Standalone 1.html` | Add the unpacked source, or unpack the standalone file |
| `reference/cmc-home-modules.dc.html` | Missing | Add it (needed only to keep Home extensible) |
| `tool/build_routes.dart` | Missing | Add the tested script; if it cannot be found, rewrite it to the format in section 5.1 |
| `cmc-data.js`, `CMC stop viewer.html` | Top level | Survey QA tooling; move to `reference/` and keep out of `assets/` |

### Toolchain

- Flutter stable. Built with **Flutter 3.47.9 / Dart 3.13.7**. The plan's samples were checked on Flutter 3.50 / Dart 3.14, which this machine does not have.
- Xcode + CocoaPods for iOS; Android SDK with a device or emulator on API 33 or later (for the notification permission flow).
- `rsvg-convert` (librsvg) for the asset script: `brew install librsvg`.

### Create the project

Run inside the project folder:

```sh
flutter create --org com.eimsky --project-name dumpster --platforms android,ios .
```

This sets `com.eimsky.dumpster` as the Android application id and the iOS bundle id. Verify in `android/app/build.gradle.kts` (`applicationId`) and in Xcode (Runner > Signing & Capabilities).

### Packages

`docs/tech.html` lists every library with its locked version, what it does and where it is used, with the languages and technical background. Update it when `pubspec.yaml` changes.

```sh
flutter pub add go_router flutter_riverpod animations shared_preferences \
  flutter_map latlong2 lucide_icons_flutter flutter_svg \
  flutter_local_notifications timezone image_picker geolocator
flutter pub add flutter_localizations --sdk=flutter
```

Versions in `pubspec.yaml`: `go_router ^18.2.0`, `flutter_riverpod ^3.5.0`, `lucide_icons_flutter ^4.0.5`, `flutter_map ^8.4.0`, `latlong2 ^0.10.1`, `animations ^3.0.0`, `shared_preferences ^2.5.6`, `flutter_svg ^2.6.0`, `flutter_local_notifications ^22.3.1`, `timezone ^0.11.2`, `image_picker ^1.2.4`, `geolocator ^14.2.0`, `intl`.

Two packages differ from the plan:

- **`flutter_local_notifications` is held at 22.x.** 23.x compiles against Android SDK platform 37, and the build failed with "Failed to find target with hash string 'android-37'" on this machine. Move to 23.x once that platform is installed; its Dart API takes named parameters, which the code already uses.
- **`flutter_launcher_icons` and `flutter_native_splash` are not used.** Their current versions need `cli_util ^0.4.1`, while `flutter_svg 2.6` needs `cli_util ^0.6.0`, so they cannot be installed together. `tool/build_assets.sh` writes the platform icon and splash files itself (section 8).

**Material import.** The code imports `package:flutter/material.dart`, which is correct for Flutter 3.47. On Flutter 3.50 that import is deprecated in favour of `package:material_ui/material_ui.dart`; change it when upgrading. `uses-material-design: false` in `pubspec.yaml` because no Material icons are used.

### `pubspec.yaml` essentials

```yaml
flutter:
  uses-material-design: false
  assets:
    - assets/data/
    - assets/data/wards/
    - assets/config/
    - assets/i18n/
    - assets/illustrations/
  fonts:
    - family: Poppins
      fonts:
        - asset: assets/fonts/Poppins-Regular.ttf
          weight: 400
        - asset: assets/fonts/Poppins-Medium.ttf
          weight: 500
        - asset: assets/fonts/Poppins-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Poppins-Bold.ttf   # Inter, Roboto, DMSans and Geist follow, the same four weights
          weight: 700
```

### Platform configuration

| Platform | Setting |
|---|---|
| Android Gradle | `android/app/build.gradle.kts`: `isCoreLibraryDesugaringEnabled = true` and `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")`, required by `flutter_local_notifications` |
| Android manifest | App label `CMC Citizen`. `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `CAMERA`, `INTERNET`. For the evening reminder also declare the `flutter_local_notifications` scheduled-notification receivers; use inexact scheduling so `SCHEDULE_EXACT_ALARM` is not needed. |
| Android activity | `android:screenOrientation="portrait"` |
| iOS `Info.plist` | `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSLocationWhenInUseUsageDescription`; `UISupportedInterfaceOrientations` = portrait only |
| Both | Also call `SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])` in `main()` |

### Map tile setting

`flutter_map` needs a tile URL. It is supplied at build time and never committed:

```sh
flutter run --dart-define=TILE_URL='https://tile.openstreetmap.org/{z}/{x}/{y}.png'
```

```dart
// lib/config/app_config.dart
const tileUrl = String.fromEnvironment('TILE_URL');
```

- The public OpenStreetMap server is for **development only**. Production needs a paid provider or self-hosted tiles; pass the URL (and key) through `--dart-define` in CI.
- If `TILE_URL` is empty: debug and profile builds fall back to the public OpenStreetMap URL (`devTileUrl`) so the app runs with a plain `flutter run`; **release builds show Track's error state** instead of a map. A release build therefore must be given `TILE_URL`.
- The map shows the provider's attribution (bottom-left, above the sheet's peek height).

### Run

```sh
dart run tool/build_routes.dart        # only when data/cmc-combined.json changed
flutter pub get
flutter run                                        # debug; falls back to OSM tiles
flutter run --dart-define=DEMO_CONTROLS=false      # hide the demo controls in Profile
flutter run --profile --dart-define=TILE_URL=...   # performance checks, real device
```

Checks before every commit: `dart format .`, `flutter analyze` (no warnings), `flutter test`.

---

## 3. Architecture

### Folder tree

```
lib/
  main.dart            ProviderScope, MaterialApp.router, text-scale clamp (max 1.3)
  app/                 router.dart, startup.dart (bootstrap: loads config, strings, prefs in parallel)
  theme/               tokens.dart, type.dart
  ui/                  generic widgets (know nothing about waste, roads or CMC)
  widgets/             domain widgets (StatusHero, RoadLine, WeekStrip ...)
  features/<name>/     home, track, schedule, report, alerts, profile, reminders
                       each: <name>_screen.dart, sections/, providers.dart
  features/debug/      demo_controls.dart, gallery_screen.dart
  features/actions.dart  resolves AppAction values to navigation / sheet calls
  data/
    models.dart        domain types
    *_repository.dart  interface + asset-backed implementation
    stores/            persisted stores (shared_preferences)
    truck_source.dart, simulated_truck_source.dart
    providers.dart     repository, truck source, clock and trip wiring (shared providers)
    notifications.dart, local_reminder_scheduler.dart
  config/              typed config: Dart consts and loaders for assets/config/*.json
  i18n/                strings.dart (loader + context.t())
  lib_util/            time, geo, format helpers (pure, unit-tested)
assets/
  data/                output of tool/build_routes.dart (committed, never hand-edited)
  config/              home.json, schedule.json, trips.json, report_topics.json, reminders.json ...
  i18n/                en.json, si.json (Sinhala), ta.json (Tamil)
  fonts/               Poppins-, Inter-, Roboto-, DMSans-, Geist-*.ttf (400-700), OFL.txt
  illustrations/       empty-state SVGs
  src/                 SVG sources for icon / splash / notification icon
  generated/           PNGs produced from assets/src
data/                  raw survey file (never shipped)
reference/             prototype sources
tool/                  build_routes.dart, build_assets.sh
test/
docs/
```

### Dependency rules

```
app ──> features ──> widgets ──> ui
                 └─> data, config, i18n, lib_util
```

- Imports only point right/down. `lib/ui` imports nothing from `widgets`, `features`, `data` or `config` (it may import `theme`).
- `features/home` imports nothing from `features/track`. Home must never pull in the map package.
- Only two files import a map package: `features/track/route_map.dart` (`maplibre`, the 3D Track map) and `features/track/map_preview.dart` (`flutter_map`, the small still previews and their saved tiles).
- Screens never read assets or `shared_preferences`. They watch providers; providers call repositories and stores.
- Repositories are async and return typed domain objects, so an API can replace the asset files without touching screens.
- A widget file stays under about 150 lines. Extract widgets as classes, not helper methods that return widgets. `const` constructors wherever possible.
- Review failures: a raw `Color(0x...)` or font size in a widget; a `TextStyle(` constructor outside `lib/theme`; a hard-coded user-visible string; a road name or coordinate in Dart code; a Material or Cupertino icon.

### Data flow

```
data/cmc-combined.json            (raw survey: 317 KB, GPS recordings, QA notes)
        │  dart run tool/build_routes.dart
        ▼
assets/data/index.json            (about 18 KB, loaded at startup)
assets/data/wards/<CODE>.json     (4 to 15 KB each, loaded on demand)
assets/config/*.json              (schedule, trips, home sections, topics, reminders ...)
assets/i18n/en.json
        │  rootBundle
        ▼
Repositories  (RoutesRepository, ScheduleRepository, TripsRepository,
               AlertsRepository, ReportsRepository)      TruckSource ──> Stream<TruckFix?>
Stores        (profile, reminders, reports, alert read state)
        │
        ▼
Riverpod providers   (profileProvider, todayPlanProvider, tripProvider,
                      truckFixProvider, collectionStatusProvider, homeSectionsProvider ...)
        │  ref.watch(provider.select(...))
        ▼
Sections and domain widgets   (StatusHeroSection, RoadLineSection, WeekStripSection ...)
        │
        ▼
Screens   (thin: a scaffold plus a list of sections)
```

### Startup sequence

Everything below runs in parallel behind the native splash (`Future.wait`), then the first frame of Home is drawn:

1. `Strings.load('en')` reads `assets/i18n/en.json`; once the saved profile is read, the profile's language (`si`, `ta`) is loaded over it.
2. `AssetRoutesRepository` reads `assets/data/index.json`.
3. Config loaders read `assets/config/*.json`.
4. `SharedPreferences.getInstance()` and the four stores decode their values.

Not loaded at startup: ward geometry (first needed by the truck simulator and Track), the map, the timezone database (initialised when the reminders sheet first saves or when notifications are rescheduled).

### State management

`flutter_riverpod` with `Notifier`, `AsyncNotifier`, `Provider`, `StreamProvider`. No code generation.

| Provider | Type | Source |
|---|---|---|
| `routesRepositoryProvider` | `Provider<RoutesRepository>` | `AssetRoutesRepository()`; overridden in tests |
| `truckSourceProvider` | `Provider<TruckSource>` | `SimulatedTruckSource`; swap for a live feed |
| `profileProvider` | `NotifierProvider<ProfileStore, Profile>` | persisted; holds ward code and road id |
| `todayPlanProvider` | `FutureProvider<DayPlan>` | `ScheduleRepository` + profile ward + clock |
| `tripProvider` | `FutureProvider<Trip?>` | `TripsRepository` for ward and shift |
| `truckFixProvider` | `StreamProvider<TruckFix?>` | `truckSource.watch(trip.id)` |
| `collectionStatusProvider` | `Provider<AsyncValue<CollectionStatus>>` | `deriveStatus(...)` over the providers above |
| `homeSectionsProvider` | `Provider<List<HomeSectionSpec>>` | `home.json` filtered by current state |
| `remindersProvider` | `NotifierProvider<RemindersStore, ReminderSettings>` | persisted |
| `reportsProvider` | `NotifierProvider<ReportsStore, List<Report>>` | persisted |
| `alertsProvider` | `Provider<List<Alert>>` | alerts repository + read-state store |
| `unreadCountProvider` | `Provider<int>` | derived; drives the tab badge and the bell dot |
| `clockProvider` | `Provider<DateTime Function()>` | `DateTime.now`; overridden in tests and the debug menu |

A truck fix must rebuild only what depends on it. Widgets watch narrow slices, for example `ref.watch(collectionStatusProvider.select((s) => s.value?.etaMin))`. The map marker moves through a `ValueNotifier<LatLng>` and does not rebuild the map.

### Status derivation

`deriveStatus(StatusInput) -> CollectionStatus` in `lib/features/home/status.dart` is a pure function. Decision order (first match wins); confirm against `renderVals()` in the prototype source during Phase 0:

| # | Condition | State | Hero value |
|---|---|---|---|
| 1 | `category == null` | `none` | "No collection today" card |
| 2 | `passedUserRoadAt != null` | `completed` | time the truck passed |
| 3 | `cancelled` and the truck has not passed | `cancelled` | "Cancelled" |
| 4 | `delay != null` and the truck has not passed | `delayed` | start of the new window |
| 5 | a fix exists and the trip has started (`progress > 0`) | `approaching` | ETA in minutes |
| 6 | otherwise | `scheduled` | start of the collection window |

- `stale = fix != null && now - fix.at > staleAfter` (5 minutes). A stale status keeps its state but the UI hides the ETA and shows "Live location unavailable".
- `etaMin` = remaining path distance from the fix to the first point of the user's road, divided by the trip's average speed, rounded up; `etaAt = now + eta`.
- `progress` = distance covered up to the user's road divided by total distance to the user's road, clamped 0..1.
- Each state has its own colours on Home's status card (`StatusLook` in `lib/theme/tokens.dart`): approaching green, scheduled blue, delayed amber (with the time planned before), passed teal, cancelled red, no collection grey. The headline or the line under it says the state in words as well. `cancelled` is only set by the demo scenario until the council's feed supplies it.
- Presentation per state (chip, tone, lead and sub text keys, buttons) is looked up in `homeStates` (`lib/config/home_states.dart`). Buttons carry an `AppAction` enum value resolved in `features/actions.dart`; config never holds closures.

---

## 4. Design system (CMC One)

The source is `CMC One.pdf`. Token names in code follow it: token `ink` is `AppColors.ink`, `radius` is `AppRadius.card`, `navClearance` is `AppSpace.navClearance`. Widgets use tokens only: no raw colours, sizes or `TextStyle(` outside `lib/theme`. Only the light theme exists.

### 4.1 Colour (`lib/theme/tokens.dart`, `AppColors`)

Build every screen from three layers: the `bg` page, `surface` cards on it, and `ink` text and icons.

| Token | Value | Use |
|---|---|---|
| `bg` | `#E6E6E4` | The page |
| `surface` | `#F5F5F3` | Cards, inputs, sheets' rows |
| `raised` | `#FFFFFF` | The open navigation tile, white rings on markers |
| `ink` / `onInk` | `#292A2C` / `#FFFFFF` | Text and icons; also the fill of primary buttons, the selected pill and a switch that is on. Never write white on ink directly, use `onInk` |
| `muted` | `#6C6D70` | Secondary text |
| `faint` | `#A4A5A7` | Chevrons and off-state marks. Never text |
| `line`, `done` | `#DCDCD9`, `#B7B8BA` | Dividers inside a card; finished parts (passed road, switch off) |
| `chip`, `glass` | black 6%, white 90% | Icon discs and neutral tags on a surface; chips and round buttons on a card or over the map |
| `heroStart` / `hero` / `heroEnd` | `#EAF9A8` / `#C6EC50` / `#A3D63B` | The hero card's gradient, top-left to bottom-right (`AppColors.heroGradient`, `AppCard.hero`) |
| `onHero`, `heroGlass` | `#292A2C`, white 90% | Everything on the hero card, and its chips and buttons. Do not use `ink` there |
| `limeSoft`, `goodBg` | `#EEF6CF`, `#E3F786` | Quiet lime tints behind ink text: the idle pill, soft highlights; a stronger one |
| `good` | `#5F8F12` | What belongs to the citizen (their address on the road line and map) and the header badge. A mark, not a text colour |
| `leaf` / `onLeaf` | `#5CB31A` / `#FFFFFF` | Ticks, the truck, the place pin |
| `danger`, `missed` | `#D9443F`, `#D32F2F` | Destructive actions; an input's error ring |
| `navBar` | `#292A2C` | The navigation bar, dark in every theme, with white icons |
| `truckPath` | `#2F6FED` | Only the truck's route line on the map |
| `pastelGreen`, `pastelButter`, `pastelPeach`, `pastelSky` | see file | Tints. `pastelButter` marks a change to the plan (delay, holiday) |
| `letterbox`, `mapBackground`, `barTrack` | see file | Around the app on a wide screen; behind map tiles; tracks |

Rules: lime is spent once per screen (Home: the status card; Alerts: the reminders card; report sent: the reference card). A status always has a word or an icon as well as its colour. `scrim` is the one colour not in the design system. Category dots (`lib/config/categories.dart`) are collection marks, not tokens.

### 4.2 Type (`lib/theme/type.dart`, `AppType`)

Poppins 400, 500 and 600 by default; the citizen can pick Inter, Roboto, DM Sans, Geist or (on iPhone) SF Pro in Profile > Font (`AppSettings.font` -> `AppLook.fontFamily`, read by every `AppType` style and the theme). Titles are large and regular weight with tight tracking; never bold a page title. Emphasis comes from weight 500, not size. Use 600 (`rowTitleLive`) only for the one thing that is live or reached: the road the truck is on, a step that is done.

| Style | Size / weight | Use |
|---|---|---|
| `heroTitle` | 46 / 600 | The hero card's headline (the countdown), on Home and in the trip sheet; shrinks to fit |
| `brandTitle` | 38 / 400 | The app's name on the splash and the welcome |
| `onboardingTitle` | 27 / 400 | A hero headline longer than 12 characters |
| `authTitle` | 25 / 400 | Reserved (no auth screens yet) |
| `pageTitle` | 24 / 400 | Screen titles (`PageHeader`) |
| `sheetTitle` | 22 / 400 | Sheet titles, the report reference |
| `sectionTitle` | 18 / 400 | Section titles (`SectionLabel`), sentence case |
| `button` | 16 / 500 | Buttons |
| `rowTitle` / `rowTitleLive` | 15 / 500 / 600 | Row titles |
| `body` | 14 / 400 | Running text |
| `rowValue` | 14 / 500 | Values, pill labels |
| `support` | 13 / 400 | A second line, in `muted` |
| `caption` | 12 / 400 | Explanations |
| `tag` | 11.5 / 500 | Status tags |
| `micro` | 10 / 500 | Map attribution and badge counts only |

Line heights and exact tracking values are this build's choice; the PDF gives sizes only. System text scale is honoured up to 1.3. The design system's own five stops (80% to 150%), bold text and wider spacing are not built.

### 4.3 Shape, spacing, size

| Token | Value |
|---|---|
| `AppRadius.card` | 26: cards, the hero card, sheets, multi-line inputs |
| `AppRadius.row` | 20: a block inside a card |
| `AppRadius.navBar`, `navItem` | 24 (top corners of the bar), 16 (the open item's tile) |
| `AppRadius.pill` | Anything short: buttons, inputs, header buttons, pills, segmented controls |
| `AppSpace.s2` to `s26` | 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 24, 26 |
| `AppSpace.page`, `pageTop` | 20 left and right; a tab page starts 16 from the top |
| `AppSpace.cardGap`, `sectionTop`, `sectionBottom` | 12 between cards; 26 above and 12 below a section title |
| `AppSpace.navClearance` | 96, so the last item clears the navigation bar |
| `AppSize` | `appMaxWidth` 430, `buttonHeight` 56, `segHeight` 46, `roundButton` 42, `iconCircle` 44, `rowIcon` 40, `navBarHeight` 64, `navBarGap` 12, `icon` 20 (18 dense, 22 navigation, 24 alone) |
| `AppShadows.marker`, `pin`, `onMap`, `navBar` | Only for things that float: over the map, and the navigation bar |

No borders and no card shadows: layers are told apart by fill. The only outline is an input's focus ring (1.4 px `ink`) or error ring (`missed`). The app is one column at phone width with `letterbox` around it on a wider screen (`lib/main.dart`).

### 4.4 Icons

Lucide only (`lucide_icons_flutter`), through the `appIcons` registry in `lib/ui/app_icon.dart`; config files name icons by registry key. Icons are `ink` (or `onInk`, `onHero`, white on the navigation bar), never filled. An icon that heads a card sits on a `chip` disc (`IconTile`, 44 px); in a setting row on a `glass` disc (`IconTile.row`, 40 px). Every icon-only button has a spoken label.

### 4.5 Generic widgets (`lib/ui`)

| Widget | Notes |
|---|---|
| `AppText` | The only way to draw text. Sentence case everywhere; there is no upper-casing |
| `AppIcon`, `IconTile`, `IconTile.row` | See 4.4 |
| `Pressable` | The one press feedback: 96% scale, 140 ms. A labelled control is its own semantics node |
| `AppButton` | Always a pill, 56 px. `primary` (ink / onInk), `hero` (glass chip on the hero card), `soft` (limeSoft), `ghost`, `danger`. Disabled = 50% opacity |
| `AppCard`, `AppCard.hero` | Surface card, radius 26, padding 16; the lime gradient card, padding 18 |
| `SectionLabel`, `RowDivider` | Section title; a `line` divider inside a card |
| `StatusChip` + `Tone` | Tags: `neutral`, `positive`, `accent`, `notice`, `info`, `onHero` |
| `AppChip` | Selectable pill: selected ink / onInk, idle limeSoft; fill and text animate together |
| `AppSwitch`, `SegmentedControl`, `SegmentProgress` | On = ink with an onInk thumb; one ink thumb sliding under the options, 46 px; step segments |
| `CircleButton` | The 42 px round button (44 px touch target) |
| `PageHeader`, `AppScaffold` | The page title, an optional second line and at most one round action on the right. No back arrow or close button on pushed screens |
| `AppInput` | Filled with surface, fully rounded, no icon, muted placeholder, focus and error rings |
| `ListRow` | Setting row: disc, title, muted second line, faint chevron |
| `Skeleton`, `EmptyState`, `ErrorState`, `ToastHost` | Loading, empty, error, and the ink toast |
| `TripBar` | How far the truck is on its way to the citizen's road, on Home's status card, Track's sheet and Track's card, only while the truck is live (on its way and reporting): one bar filling in green; the phone vibrates once when the truck is one road away and when it is on the road |
| `Reveal`, `staggered`, `PopIn`, `FluidSwitcher`, `FluidColor` | Motion, see section 7 |

### 4.6 Domain widgets (`lib/widgets`)

| Widget | Notes |
|---|---|
| `StatusHero` | The hero card on Home: a tag, a headline, one sentence, the progress line, two glass buttons |
| `RoadLine` | The trip as a vertical line. The truck is a leaf disc, the citizen's address a `good` dot on a limeSoft row, passed roads `done`  The truck's road is a red dot in a white ring that blinks while the truck is reporting. |
| `WeekStrip`, `CategoryLegend` | Seven pills; selected = ink, today = limeSoft |
| `NoticeCard`, `InfoBanner`, `ReportCard`, `StatusTimeline` | Notices, banners, a report row, the five-step timeline (done steps are leaf ticks in weight 600) |
| `BottomTabs` (`capsule_tab_bar.dart`) | Floating navigation bar: a `navBar` capsule 20 px from the sides and 12 px above the bottom, with a shadow; icons only, the open item an onHero glyph on a white circle that slides between items; `good` badge. Track is on it only with a truck to follow (`CollectionState.truckOut`: approaching or delayed), while it is the open tab, or during the tour |

### 4.7 Content rules applied

Address the citizen as "you" and the council as "we". Talk about the citizen's address, never "your road"; a road is named only as where the truck is. A lost GPS signal is "No live signal", not an error. Planned times use the 24-hour clock with an en dash (`formatPlanned`, `formatWindow`: "07:00–10:00"); live estimates and recorded times use the 12-hour clock (`formatTime`: "9:42 AM"). Sentence case, no exclamation marks, no emoji. The brand name is "CMC One". Not every string has been reviewed against these rules; the home, track, road-line, reminder and alert-title strings were.

---

### 4.8 Themes, accessibility settings and the settings screens

**Palettes.** `AppColors` values are getters backed by `AppColors.palette` (`AppPalette.light`, `AppPalette.night`, and `.highContrast` of either), so colours are not `const`. `App` in `lib/main.dart` watches `settingsProvider`, picks the palette (Appearance: same as phone, light, dark; plus the High contrast switch), sets the `AppLook` flags (`wideSpacing`, `haptics`, `longToasts`, `pastel`, `navLabels`) and, when the look changes, marks every element for rebuild and repaint so screens keep their state. A new colour goes into `AppPalette` in all three places (light, night, `_with`).

**Root `MediaQuery`.** Text scale is the phone's scale clamped to 0.8-1.3 multiplied by the app's stop (80, 90, 100, 125, 150%); Bold text sets `boldText`, Reduce motion sets `disableAnimations`, High contrast sets `highContrast`. `AppType` styles are getters and add letter and word spacing when Wider text spacing is on.

**Shared pieces.** `lib/ui/setting_row.dart` (`SettingsCard`, `SettingRow`: icon disc, title, subtitle, then a value, switch or chevron; discs take a pastel tint when Colour style is Pastel), `lib/ui/app_sheet.dart` (`showAppSheet`, `showOptionSheet`, `showTextSheet`, `showConfirm`), `lib/widgets/avatar.dart` (`ProfilePicture`, 25 drawn avatars).

**Screens (`lib/features/profile/`).**

| File | What it does |
|---|---|
| `profile_screen.dart` | The tab: picture, name, mobile, the four cards, Log out. Language, Appearance, Colour style, Map style and Privacy policy open sheets. |
| `picture_sheet.dart` | 25 avatars in a 5-column grid, Take a photo, Choose a photo (800 x 800, quality 85, copied into the app's documents folder), Remove photo. |
| `details_screen.dart` | Read-only name, mobile and email. Only the picture can be changed in the app. |
| `accessibility_screen.dart` | Text size slider with a sample line, Bold text, Wider text spacing, High contrast, Reduce motion, Names on the bottom bar, Keep messages on screen longer, Vibrate on touch. |
| `address_search_screen.dart` | **The one address (16 Dec 2026).** The app keeps a single address, the collection address (Profile → Garbage collection; there is no separate "My address"): the profile's house number, ward and road, and uses it everywhere: Home, collection days, tracking, alerts and reports. `/profile/address` (Home's search bar, Profile, Alerts) chooses it: a search box, then "Use my current location" and the My places cards (the one in use green with a check; tapping another switches to it and closes the search; Add a place at the end). There is no list of roads until something is typed; typing filters My places and lists the matching roads. The house number is set on each place's form, not here. Switching away from an address that was never saved keeps it as an unnamed place (shown as "Home"). Profile no longer lists saved places (the "My addresses" screen was removed); saved places live on Home only (next row). |
| `address_form_screen.dart` | Add or edit a saved place, from "My places" on Home (`/profile/addresses/edit?id=`); at most 10. **Every place is a collection address** (house number, ward, road): quick names (Home, Work, Other), the road from Search (road suggestions from the route data) or This location (nearest road to one position read) and must be picked, not typed, an optional house number, a map preview when the place has a position, and Delete with a confirmation. Saving the place in use also changes the profile's address; the place in use cannot be deleted. |
| `alert_settings_screen.dart` | Today's alerts, My details summary with Log out, collection address, the alert switches (stored in `ReminderSettings`), language. |

**Map styles.** `lib/config/map_styles.dart` maps `MapStyle` to a tile URL and credit line. Streets, Outdoors and Satellite read `TILE_URL_STREETS`, `TILE_URL_OUTDOORS` and `TILE_URL_SATELLITE`; without them, non-release builds use public development servers and release builds fall back to the default style.

### 4.9 Splash, Sign in and account set-up (`lib/features/auth/`)

Every launch starts at `/splash` (`SplashScreen`: the app's mark, "CMC: Eco Track" and a tagline in the app's light or dark mode, on soft round washes of colour (`widgets/soft_backdrop.dart`, shared with the tour), over the Colombo skyline (`widgets/colombo_skyline.dart`: `assets/illustrations/colombo_skyline.webp`, its lines lightened in dark mode; also faint at the foot of the dark panel on the sign-in pages, behind the form); for 1.6 s), which moves on to `/welcome` when nobody is signed in, or to `/home`.

**Sign-in flow (21 Dec 2026).** After a fresh install the splash leads to `/onboarding`, shown once to everyone (`Session.introSeen`), then to `/welcome`; later launches go straight there. The language is not asked: the app starts in English and Profile → Language changes it. `/welcome` has a small dark panel, slid up from the foot like a bottom sheet, with Sign up and Sign in; Log out returns to it. Sign in: `/login` (mobile number) → `/otp` (6-digit code) → `/home`. Sign up, linked from Sign in: `/signup` (first name, last name, mobile number, optional email; Sign up sends the code) → `/otp` → `/signup/terms`. A new number on Sign in goes from its code to `/signup`, with the number filled in and no second code; a number with an account on Sign up is signed in to it. Agreeing to the terms creates the account; the collection address is chosen next, over Home: that screen starts with "Use my current location" and the wards (tap one for its roads), and search forgives spelling, "Road" for "Rd", house numbers and small typing mistakes (`lib_util/road_search.dart`). There are no passwords. The number and details are held in memory only (`signupProvider`), so closing the app half way starts again. The router's `redirect` sends the code page without a number, the terms without a confirmed number, and every other path without a session, to `/welcome`.

 `SessionStore` (`session.v1`: `signedIn`, `tourPending`, `toured`, `addressPending`, `introSeen`) holds the state. The first time someone with an account, or the demo, reaches the tabs on a phone (not after Sign up, which has the address to choose), `AppTour` (`lib/features/tour/app_tour.dart`) walks through the tabs one page at a time: a welcome card, then each tab's page opens behind a veil with its bar item lit and a card saying what it is for. Done, Skip or Not now sets `toured`, so it does not come back on later logins; "App tour" in Profile → Help shows it again.

| File | What it does |
|---|---|
| `onboarding_screen.dart` | The onboarding, once after a fresh install and before Sign up and Sign in: four swipeable pages (`onboardingPages`: number and illustration; strings `onboard.N.title`, `.body`), Skip, page dots, and Continue on the last page. To add a page, add an entry and its two strings. |
| `welcome_screen.dart` | The logo in the splash's look, and the dark panel (`AppColors.deep`) with Sign up and Sign in. |
| `login_screen.dart` | Sign in: the mobile number, Send code, the link to Sign up and, while there is no server, three dots in the top right corner that open a sheet with Use the demo account. |
| `otp_screen.dart` | The 6-digit code, checked when the last digit is in; Change number; Send a new code after 30 seconds (`resendAfter`). |
| `signup_screen.dart` | Sign up, step 1 of 2: first name, last name, mobile number, optional email; then the code is sent. They become the profile shown in My details once the terms are agreed to. |
| `terms_screen.dart` | Step 2: the terms (`termsParts`, strings `terms.<id>.title`, `.body`), a box to tick, Agree and finish. Creating the account also sets a first avatar from the name (`avatarForName` in `widgets/avatar.dart`, using `guessGender` in `lib_util/name_gender.dart`: Sinhala, Tamil, Muslim and English names in all three scripts; a neutral avatar when the name does not tell; the guess is never shown or stored). **The wording is a draft: replace it with the council's own.** |
| `auth_service.dart` | `AuthService` (`sendCode`, `verifyCode`, `signUp`), the sign-in in progress, and the checks for mobile numbers and emails. **`DemoAuthService` has no server: no message is sent, the code is always 123456 (shown on the page), and the only account it knows is the profile saved on this phone.** Replace it through `authServiceProvider` when the council's API exists. |
| `auth_widgets.dart` | The shared look (21 Dec 2026): `AuthBackdrop` (the splash's washes of colour), `DeepPanel` (the dark green panel that slides up from the foot, like a bottom sheet, with the Colombo skyline along its own foot) and `AuthPage` (logo over a panel with the form; long forms scroll). Also the fields, and `logOut` (asks, clears the session, shows the welcome), used by Profile and Alerts & settings. On the panel use `ButtonVariant.deep` / `deepQuiet`, `AppInput(onDeep: true)` and the `onDeep` colours. |
| `brand_mark.dart` | The truck on the hero gradient, standing in for the CMC One logo until its file is supplied. |

## 5. Data

### 5.1 Raw survey file and generated assets

`data/cmc-combined.json` (version 1, generated 2026-12-02):

| Fact | Value |
|---|---|
| Wards | 8: `ALM` Aluthmawatha (10 routes), `BLM` Bloemendhal (13), `KTE` Kotahena East (8), `KTW` Kotahena West (11), `LNP` Lunupokuna (13), `MHW` Mahawaththa (8), `MOD` Modara (12), `MTK` Mattakkuliya (38) |
| Routes | 101 (one route = one road; a road can belong to two wards) |
| Stops | 401, named only "S01", "S02" ... |
| Council road list (`excelRoads`) | 121 roads, 20 with `hasData: false` |
| Routes with no shift tag | 13 (treated as day shift) |
| Survey QA notes (`issues`) | 36 |
| Per route | `roadId`, `name`, `wards`, `shiftTags` (`D` / `N`), `distanceM`, `stops[]` (`seq`, `lat`, `lng`), `sources[].sessions[].track[]` of `[lat, lng, time, accuracy, speed]` |

Most of the file is raw GPS recordings the app does not need. `dart run tool/build_routes.dart` reduces it (317 KB to about 64 KB) and splits it:

**`assets/data/index.json`** (about 18 KB, loaded at startup)

```json
{
  "wards": [
    { "code": "MTK", "name": "Mattakkuliya", "routeIds": ["RD0063", "..."], "bbox": [6.96, 79.86, 6.99, 79.89] }
  ],
  "routes": [
    { "id": "RD0074", "name": "Church Rd", "wards": ["MTK"], "shifts": ["D"],
      "stopCount": 3, "distanceM": 412, "bbox": [6.97, 79.87, 6.98, 79.88] }
  ],
  "unsurveyed": [
    { "id": "RD0024", "name": "...", "wards": ["ALM"] }
  ]
}
```

`bbox` is `[south, west, north, east]`. `shifts` may be empty (treat as day). `unsurveyed` entries become `RouteSummary(surveyed: false)`. The numbers above are illustrative; check the real output.

**`assets/data/wards/<CODE>.json`** (4 to 15 KB each, loaded only for the user's ward)

```json
{ "routes": [
  { "id": "RD0074",
    "stops": [ { "id": "RD0074-S01", "seq": 1, "lat": 6.97, "lng": 79.87 } ],
    "path": [ [6.97, 79.87], [6.971, 79.871] ] }
] }
```

`path` is the simplified drive path as `[lat, lng]` pairs.

**Refreshing route data**

1. Replace `data/cmc-combined.json`.
2. `dart run tool/build_routes.dart`.
3. `flutter test` (the repository tests assert ward and route counts and that every id in `trips.json` exists).
4. Commit the raw file and the generated files together.

Never edit generated files by hand. CI runs the tool and fails if `git diff --exit-code assets/data` reports a change. The raw file stays in `data/`, outside `assets/`, so it never ships.

### 5.2 Domain types and repositories

Types in `lib/data/models.dart`: `Shift`, `GeoBox`, `Ward`, `RouteSummary`, `Stop`, `RouteGeometry`, plus `Trip`, `Vehicle`, `DayPlan`, `ScheduleException`, `Alert`, `Report`, `ReminderSettings`, `Profile`.

| Repository | Methods | v1 backing |
|---|---|---|
| `RoutesRepository` | `wards()`, `routesInWard(code)`, `route(id)`, `geometry(wardCode, routeId)`, `search(query, {limit = 20})` | `index.json`, `wards/<CODE>.json`; index and each ward file cached as a `Future` |
| `ScheduleRepository` | `week(wardCode, anyDayInWeek)`, `day(wardCode, date)`, `window()` | `schedule.json` |
| `TripsRepository` | `tripFor(wardCode, shift)` | `trips.json`; falls back to the ward's `routeIds` in order |
| `AlertsRepository` | `alerts()` | `alerts.json` seed + alerts generated locally (report created, simulator events) |
| `ReportsRepository` | `all()`, `create(draft)`, `byId(ref)` | `ReportsStore` |

`TruckSource.watch(tripId)` returns `Stream<TruckFix?>` (`at`, `position`, `roadId`, `progress`); `null` means the signal is lost. Every trip has a fixed start time (`Trip.startMinute`, from `trips.json`), the same on every collection day. `SimulatedTruckSource` puts the truck where the phone's clock (`clockProvider`) says it is: (now − start) × `truckSpeedMps` along the concatenated `path` of the trip's roads, worked out afresh every 4 s, so it is right however late the app is opened. Before the start there is no fix (Scheduled), then the truck is on its way, and after the user's road the state is Passed with the time it really passed; a day with no collection has no trip. The fleet map follows the same start times (`fleetPointAt`): waiting, live, finished or not out today. **Only Developer tools can override this** (`SimScenario`, shown while `DEMO_CONTROLS` is true, which is the default; `SimSettingsNotifier.set` does nothing without it). "Phone's clock" is the default and is back after a restart. The other choices (approaching, scheduled, passed, delayed, cancelled, no collection) play a state at any time of day, and make the fleet drive round and round. Developer tools also freezes the signal to show the stale-GPS state (it re-sends the last fix back-dated 14 minutes), runs a played truck at 8x, restarts it (neither applies to the clock), and opens the design gallery. **Floating button** in Developer tools (`AppSettings.devBubble`, off by default) puts a circle over every screen (`lib/features/debug/dev_bubble.dart`): it can be dragged, shows the state being played, and opens the same controls (`sim_controls.dart`) in a sheet. Build with `--dart-define=DEMO_CONTROLS=false` to hide it.

### 5.3 Persisted stores

`shared_preferences`, one JSON value per store, each with a `v` field for migrations.

| Key | Content |
|---|---|
| `profile.v1` | Demo user name, mobile, email, picture (`avatar:N` or a file path), ward code, road id, locale |
| `addresses.v1` | Saved places for "My places" on Home: name, road name as shown, house number, ward, road id, optional lat/lng; at most 10. Places saved before 16 Dec 2026 have no road and must be edited before they can be used |
| `session.v1` | Whether someone is signed in, whether the onboarding and the tab tour were seen or are due, and whether a new account still has to choose its address |
| `settings.v1` | `AppSettings`: appearance, colour style, map style, text scale, bold text, wider spacing, high contrast, reduce motion, names on the bar, long toasts, vibration |
| `reminders.v1` | Four toggles and their selected options |
| `reports.v1` | List of reports (reference, topic, collection, photo path, location, note, contact preference, status, created at) |
| `alerts.read.v1` | Set of read alert ids |
| `alerts.local.v1` | Alerts created on the device: truck near, truck passed, report sent |

### 5.4 Config files (`assets/config/`)

All are plain JSON (no comments), loaded once at startup. Text is referenced by string-table key; icons by registry name.

| File | Controls | Shape |
|---|---|---|
| `home_simple.json` | The same, for Home in Simple mode | As `home.json` |
| `home.json` | Which sections Home shows, in what order, in which states | `[{ "id", "type", "props"?, "when"? }]`; `when` lists `CollectionState` names; absent = always |
| `schedule.json` | Category per ward per weekday, collection window, holiday exceptions | `{ "window": {"start","end"}, "wards": { "MTK": {"1":"org", ... "7": null} }, "default": {...}, "exceptions": [{ "date", "movedTo", "category", "noticeKey" }] }`; weekday 1 = Monday |
| `trips.json` | Ordered roads for one truck trip per ward and shift, and the vehicle; `startTimes` is when each shift's trips set off (`D`, `N`), and a trip may set its own `start` | `{ "MTK": { "D": [{ "id", "start", "vehicle": {"operator","name","plate"}, "roadIds": [...] }] }, "startTimes": { "D": "07:00", "N": "19:00" } }` |
| `tabs.json` | Tab bar items | `[{ "id", "path", "icon", "labelKey" }]` |
| `report_topics.json` | Six report topics | `[{ "id", "labelKey", "subKey", "icon", "tint" }]` |
| `report_steps.json` | Five status-timeline steps | `[{ "id", "labelKey", "subKey" }]` |
| `contact_options.json` | SMS / Call / No contact | `[{ "id", "labelKey" }]` |
| `reminders.json` | Four reminder types and their chip options (`6:00 PM / 8:00 PM / 9:00 PM`, `5 / 10 / 15 min before`) | `[{ "id", "titleKey", "subKey", "icon", "options": [{ "value", "labelKey" }], "default" }]` |
| `profile.json` | Help rows and the languages (the other Profile rows are laid out in `profile_screen.dart`) | `{ "help": [...], "languages": [{ "code", "label" }] }` |
| `demo.json` | Demo user, council name, seed report, first report number and reference prefix, simulator settings (`truckSpeedMps`, `startMinutesAway`, `staleMinutes`, `delayHours`) | one object |
| `alerts.json` | Seed alerts | `[{ "id", "at", "titleKey", "bodyKey", "icon", "target" }]`; `target` is `/track`, `/schedule` or `/report` |
| `lib/config/home_states.dart` | Presentation per collection state (Dart const, because it is keyed by an enum and references `AppAction`) | see plan section 7 |
| `lib/config/categories.dart` | Category colours and string keys | Dart const |

The sample trip `trip-mtk-d1` uses real ids: `RD0063` Ferguson Rd, `RD0092` St. Mary's Ln, `RD0076` Aluthmawatha (area), `RD0074` Church Rd, `RD0069` Malwaththa Rd, `RD0071` Sumithpura. The demo user's service address is `RD0074` Church Rd, ward `MTK`. Vehicle: Carekleen, Truck 07, `WP LK-4821`.

The collection calendar, trip order and live positions are **not** in the survey file. `schedule.json`, `trips.json` and the simulator are placeholders that need a real source (section 11).

### 5.5 Strings

`assets/i18n/en.json` is a flat map of key to text with `{name}` placeholders.

```json
{ "home.sub.approaching": "The truck is on {road}. Expected at your road around {time}." }
```

```dart
context.t('home.sub.approaching', {'road': road.name, 'time': formatTime(eta)})
```

- `Strings.load(locale)` reads the file once at startup.
- A missing key shows the key itself and fails an `assert` in debug.
- Copy the English text exactly from the prototype, including: *"Passed" means the truck drove the road; it does not confirm your bag was collected.* and *Alerts follow your service address, not your phone's location.*
- Key prefixes: `tab.`, `action.`, `home.`, `track.`, `schedule.`, `report.`, `alerts.`, `reminders.`, `profile.`, `cat.`, `notice.`, `state.` (loading / empty / error), `a11y.` (semantic labels), and for the profile screens `picture.`, `details.`, `access.`, `addr.`, `alertset.`, `privacy.`.
- A test walks every config file and `home_states.dart` and asserts each referenced key exists in `en.json`.

---

## 6. How-to recipes

### 6.1 Add a home section

1. Write the widget in `lib/features/home/sections/<name>_section.dart`. It is a `ConsumerWidget` that watches its own providers and handles its own loading and empty state.
2. Register it in `sectionRegistry` in `home_screen.dart`:
   ```dart
   'services': (p) => ServicesSection(columns: p['columns'] as int? ?? 2),
   ```
3. Add an entry to `assets/config/home.json`:
   ```json
   { "id": "services", "type": "services", "props": { "columns": 2 }, "when": ["scheduled", "completed"] }
   ```
4. Add its strings to `en.json`. Run the config-keys test.

This is how the "CMC services" exploration (`reference/cmc-home-modules.dc.html`) can be added later without rewriting Home.

### 6.2 Add a report topic

1. Add an entry to `assets/config/report_topics.json` (`id`, `labelKey`, `subKey`, `icon`, `tint`).
2. Add the two strings. If the icon is new, add it to `appIcons`.
3. The landing grid and `/report/new?topic=<id>` pick it up; no widget changes.

### 6.3 Add a ward schedule

1. In `assets/config/schedule.json`, add the ward code under `wards` with keys `"1"` (Monday) to `"7"`; value is `org`, `rec`, `res` or `null`. Wards not listed use `default`.
2. For a holiday move, add to `exceptions`: `{ "date": "2026-12-25", "movedTo": "2026-12-26", "category": "res", "noticeKey": "notice.christmas" }` and add the notice string.
3. Optionally add the ward's trip order to `trips.json`; without it the trip follows the ward's `routeIds`.

### 6.4 Languages

English, Sinhala and Tamil ship (16 Dec 2026): `assets/i18n/en.json`, `si.json`, `ta.json`, the same keys in the same order. Profile → Language (and Alert settings → Language) saves `Profile.locale`; `App` (`lib/main.dart`) hears the change, loads the table (`Strings.load`), sets `Intl.defaultLocale` so `DateFormat` gives Sinhala or Tamil day and month names and AM/PM, sets `MaterialApp.locale`, rebuilds every widget in place (no screen or typed text is lost) and re-sends the evening reminders in the new language. Startup loads the saved language before the first frame. `Strings.load` puts the language over English, so a key missing from `si.json`/`ta.json` shows in English rather than as its key.

The Sinhala and Tamil text was machine-translated (Sri Lankan usage, a shared glossary: e.g. collection address = කසළ එකතු කරන ලිපිනය / சேகரிப்பு முகவரி, ward = කොට්ඨාසය / வட்டாரம், tabs මුල් පිටුව · ලුහුබැඳීම · කාලසටහන · පැමිණිලි · පැතිකඩ and முகப்பு · கண்காணி · அட்டவணை · முறையிடு · சுயவிவரம்). Have native speakers at the council review it before release. Poppins has no Sinhala or Tamil letters: those come from the phone's own fonts (Noto on Android, Sangam MN on iOS). Long labels shrink to fit where space is fixed: the bottom bar's names and the time column of the road line.

To add a language: copy `en.json` to `<code>.json` and translate every value, keeping keys and `{placeholders}`; add the code to `Strings.supported` and to `languages` in `profile.json`. `test/i18n_test.dart` checks every language has every key, with the same placeholders.

### 6.5 Replace the simulated truck with a live feed

1. Implement `TruckSource`:
   ```dart
   class LiveTruckSource implements TruckSource {
     @override
     Stream<TruckFix?> watch(String tripId) => /* WebSocket / SSE / polling */;
   }
   ```
   Emit a `TruckFix` per update and `null` when the connection drops. Snap `position` to the trip path to compute `roadId` and `progress` (helpers in `lib_util/geo.dart`).
2. Swap the wiring in `lib/data/providers.dart`: `truckSourceProvider = Provider<TruckSource>((ref) => LiveTruckSource(...))`.
3. Nothing else changes: `deriveStatus` already marks a fix older than 5 minutes as stale, and screens only see `CollectionStatus`.
4. Set `passedUserRoadAt` from the feed if it reports it; otherwise keep the local rule (first fix whose progress is past the user's road).

### 6.6 Replace an asset repository with an API

1. Write `ApiRoutesRepository implements RoutesRepository` (same five methods, same return types). Map the API payload to the domain types in `models.dart`; do not leak DTOs.
2. Override the provider in `lib/data/providers.dart`. Keep `AssetRoutesRepository` as the offline fallback and in tests.
3. Cache as the asset implementation does: one in-flight `Future` per resource so parallel callers share a request.
4. The same steps apply to `ScheduleRepository`, `TripsRepository`, `AlertsRepository` and `ReportsRepository`.

### 6.7 Add an icon

Add one line to `appIcons` in `lib/ui/app_icon.dart`. Use the name in widgets (`AppIcon('name')`) or config (`"icon": "name"`).

---

## 7. Motion

One duration and one curve so the app moves as a whole. All values are `AppMotion` tokens. With Reduce motion on, things appear in place; motion is never the only signal of a change.

| Token | Value | Use |
|---|---|---|
| `base`, `curve` | 300 ms, ease-out cubic | Selection, fills and text colours (they animate together), switches, the navigation tile, size changes |
| `press`, `pressScale` | 140 ms, 0.96 | Anything tappable shrinks while pressed (`Pressable`). No ripple is drawn |
| `enter`, `enterRise`, `stagger`, `staggerMax` | 460 ms, 16 px, 55 ms, 10 | Content appears with a fade and a rise; items in a list start 55 ms apart, up to ten (`Reveal`, `staggered`) |
| `screen`, `screenRise` | 420 ms, 20 px | Screens change with a fade and a slight upward slide. Used for tab changes (`_TabLayer`) and pushed screens on Android (`_screen` in `lib/app/router.dart`). On iOS pushed screens use `CupertinoPage`, the platform's own transition |
| `progress` | 800 ms | The hero progress line follows a new truck fix |
| `toast` | 2.6 s | How long a toast stays |

| Widget (`lib/ui/motion.dart`) | What it does |
|---|---|
| `Reveal(index:)` | Fades in and rises once, the first time it is built; kept alive in lists so scrolling does not replay it |
| `staggered(children)` | Wraps a list's children (not spacers) in `Reveal` with rising indexes |
| `PopIn(trigger:)` | Grows from 70% with a fade; replays when `trigger` changes (the badge count) |
| `FluidSwitcher` | Cross-fade with a small rise, and the size change is animated (hero headline, Schedule day card) |
| `FluidColor` | Eases a colour (navigation glyphs) |

Other motion: the report flow's steps use a horizontal shared-axis switch; the trip sheet snaps between 28%, 56% and 88%; the truck marker glides between fixes and pulses while live; scrolling rubber-bands on both platforms (`_FluidScroll` in `lib/main.dart`).

Frame timings have not been measured. `Reveal` and `_TabLayer` use `Opacity` over whole sections for under half a second; check them in profile mode on a real device.

---

## 8. Assets

Everything visual is authored in this repo. Only Poppins and pub packages come from outside.

| Asset | Spec |
|---|---|
| `assets/launcher/mark.svg` | **The app's mark (supplied 17 Dec 2026, redrawn as a vector from the supplied PNG):** a pin drawn as one open black stroke ending in a tick, with a lime dot (`#B3D960`), on off-white `#F2F1ED`. The stroke is `currentColor`. Every launcher icon (Android adaptive, themed and legacy, iOS), every splash (Android 12+, older Android, iOS launch screen, the Flutter splash screen), the notification icon and the logo on Log in and Create account (`BrandMark`, which gives the stroke the page's ink, so it shows in dark mode) come from it: `sh tool/build_assets.sh`. It replaces the Eco Track pin-truck-leaves artwork (`eco_track_*.png`, 16 Dec 2026). `assets/launcher/cmc_mark.svg` (a lime truck on green, briefly the Android icon) and its `res/drawable/cmc_mark_foreground.xml` and `res/values/cmc_mark.xml` are no longer used |
| `assets/src/icon.svg`, `splash.svg` | **No longer used** (the old truck-glyph placeholder icon and splash); the Eco Track layers replace them on every platform |
| `assets/src/adaptive-foreground.svg` | Same glyph on transparent, inside the 66% safe zone (no longer used on Android) |
| `assets/src/adaptive-monochrome.svg` | Glyph only, single colour; no longer used (the Eco Track icon has no themed-icon layer yet) |
| `assets/src/splash.svg` | Glyph only on transparent, 512 square; iOS launch image only |
| `assets/src/notification-icon.svg` | White glyph on transparent, 96 px; also copied to Android `res/drawable` |
| `assets/illustrations/no_alerts.svg`, `no_reports.svg`, `no_collection.svg` | Simple line illustrations, shown with `flutter_svg` |
| Map markers | Widgets: `TruckMarker` (the 3D compactor truck, turned to face its direction of travel, over a leaf pulse; greyscale and still when there is no live signal. Its pictures are three sheets of 48, one per camera lean (flat, 3D, drive view), `assets/illustrations/truck_marker_<pitch>.webp`, rendered from the model in `tool/truck_marker/truck.js`: `cd tool/truck_marker && npm install && npm run render`), `HomeMarker` (glass label over a `good` dot), `StopDot` (ink dot, white ring). The route line is `truckPath`, 5 px, round caps |
| Photo placeholder | Striped tile drawn with a `CustomPainter` |
| Fonts | `Poppins-Regular/Medium/SemiBold/Bold.ttf` from the Google Fonts repository, with `OFL.txt` beside them |

### Regenerate

```sh
sh tool/build_assets.sh            # needs rsvg-convert; ends by running the next line
sh tool/build_launcher_icon.sh     # every launcher icon and splash logo, Android and iOS; needs ImageMagick 7
```

The first script rasterises `assets/src/*.svg` with `rsvg-convert`; the second resizes the two `assets/launcher` layers with `magick`. Both write every platform file directly. It does not use `flutter_launcher_icons` or `flutter_native_splash` (see section 2 for why).

| Output | From |
|---|---|
| `assets/generated/*.png` (icon 1024 on white, adaptive layers 1024, notification icon 96) | reference copies for store listings |
| `android/.../res/drawable-*/eco_track_background.png`, `eco_track_foreground.png`, `eco_track_monochrome.png` | adaptive icon layers, 108 dp: `#F2F1ED`, and the mark drawn small (its square 42 dp of the 72 dp that show, as in the supplied artwork), plus a white copy for Android 13+ themed icons |
| `android/.../res/drawable-*/splash_icon.png` | the mark on a 108 dp layer, larger, for the Android 12+ splash, so it matches the Flutter splash screen that follows |
| `android/.../res/drawable-night-*/splash_icon.png`, `splash.png`, `values-night/colors.xml` | the native splash in dark mode: the mark with its stroke in light ink on `#1F2022`, as the Flutter splash screen that follows (the native splash follows the phone's dark mode; the Flutter one the app's) |
| `android/.../res/drawable-nodpi/notif_truck_drive_NN.png`, `drawable/notif_truck_drive.xml` | the live trip card's driving truck: Track's `TruckPicture` while it drives, 15 frames of one 1.5 s loop (`flutter test tool/notif_truck_frames_test.dart`), played by a ProgressBar in the card while the truck is on its way |
| `android/.../res/mipmap-*/ic_launcher.png`, `ic_launcher_round.png` | legacy icons for Android 7.x: the mark on `#F2F1ED`, square and circle |
| `android/.../res/drawable-*/splash.png` | the foreground at 200 dp, for the splash before Android 12 |
| `android/.../res/drawable-*/ic_stat_mark.png` | `notification-icon.svg`, the mark in white; the small icon of every notification (`LocalReminderScheduler`, `LiveTripNotifications.kt`) |
| `android/.../res/layout/notif_trip_*.xml`, `kotlin/.../NotifText.kt` | the live trip card (shade and lock screen). Its texts are drawn as pictures in the app's font (Profile > Font, Poppins by default; Medium for the road names and the collapsed line), because Android does not load an app's fonts in a notification layout; the layouts tint them with `notif_ink`/`notif_muted`, so they follow light and dark mode, and each carries its text as a content description. Text Android draws itself (the app-name row, the reminders from `LocalReminderScheduler`, the lock-screen clock) stays in the phone's font |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png` | the mark on `#F2F1ED`, opaque, its square at 59% of the icon (iOS rounds the corners) |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/*.png` | the foreground at 168 pt, on the storyboard's white page |

These hand-written files complete the set and are not regenerated: `res/mipmap-anydpi-v26/ic_launcher.xml` and `ic_launcher_round.xml` (adaptive icon), `res/values/colors.xml` (`hero`, `bg`, `splash_bg` white), `res/drawable*/launch_background.xml`, `res/values*/styles.xml` (including `values-v31` and `values-night-v31` for the Android 12 splash: `night` outranks `v31`, so dark mode needs its own copy), and the white background colour in `ios/Runner/Base.lproj/LaunchScreen.storyboard`.

The Eco Track launcher icon (in the app drawer) and the Flutter splash screen were seen on the Android 12 emulator; the system splash icon only shows on a launch from the launcher, which was not recorded, and the pre-Android 12 splash was not run. The iOS icon set and launch screen were generated but never run.

---

## 9. Testing and performance

### Tests (`flutter_test`)

| File | What is tested |
|---|---|
| `test/status_test.dart` | `deriveStatus`, every branch: none, scheduled, approaching, completed, delayed; stale fix; fix exactly at the 5-minute threshold; delay with and without a fix; ETA and progress values; a road that is not on the trip |
| `test/data_test.dart` | Against the real generated assets: 8 wards, 38 MTK routes, 101 surveyed and 20 unsurveyed roads, geometry lookup, unknown ward returns `null`, search is case-insensitive and limited; schedule week, holiday move, default week; the MTK trip plan and derived trips; road line phases; the simulator drives forward and freezes with a back-dated fix |
| `test/config_test.dart` | Every string key in config and every key used in `lib/` exists in `en.json`; every icon name is in `appIcons`; every home section type is registered; profile row actions resolve; every road id in `trips.json` and `demo.json` exists in the index |
| `test/app_test.dart` | The whole app starts on Home, switches tabs, "Mark all read" persists, the reminders sheet opens and a row hides its chips when turned off |

**Not written yet:** golden tests for `StatusHero`, a semantics audit, store round-trip tests, `lib_util` formatting tests, and tests for the report flow's back behaviour.

The repository tests read the real files through `FileAssetBundle` (`test/support.dart`). `test/app_test.dart` uses the real clock, so its assertions avoid anything that depends on the day or time.

CI: `dart format --set-exit-if-changed .`, `flutter analyze`, `flutter test`, then `dart run tool/build_routes.dart && git diff --exit-code assets/data`.

### Performance budget

| Rule | How it is met |
|---|---|
| Cold start to interactive Home under 2 s on mid-range Android | Startup reads only `index.json`, config and the string table, in parallel; fonts bundled; no network |
| Home builds no map | `features/home` imports nothing from `features/track`; Track tab is not built until first visited |
| A truck fix rebuilds only ETA text and the road line | One `StreamProvider`; `select` on narrow slices; marker via `ValueNotifier` |
| Smooth sheet drag | `RepaintBoundary` around the map, the pulsing truck marker and the hero progress bar |
| Cheap painting | No `Opacity`, `ClipPath` or `BackdropFilter` over large areas; the header is plain content, with no blur or pinned surface |
| Lists | `ListView.builder` / slivers; never a `Column` in a scroll view for data of unknown length |
| Photos | `image_picker` with `maxWidth: 1280`, `imageQuality: 70` |

### Measured numbers

Only the APK size has been measured. The rest needs profile mode on a real mid-range Android device with the performance overlay.

| Measure | Target | Measured | Device / date |
|---|---|---|---|
| Cold start to interactive Home | < 2 s | not measured | |
| Tab switch, worst frame | < 16 ms | not measured | |
| Trip sheet drag, worst frame (build / raster) | < 16 ms | not measured | |
| Truck fix, widgets rebuilt | ETA + road line only | not measured | |
| Release APK size (`flutter build apk --release --target-platform android-arm64`) | record | 22.8 MB (18 MB native code, 2 MB assets) | 12 Dec 2026 |
| Memory on Track after 5 min | record | not measured | |

---

## 10. Release

### Versioning

`version: <major>.<minor>.<patch>+<build>` in `pubspec.yaml`. The build number increases with every store upload. The Profile version line reads it at run time.

### Android

1. Create an upload keystore once; keep it and its passwords out of the repo.
2. `android/key.properties` (git-ignored) holds `storeFile`, `storePassword`, `keyAlias`, `keyPassword`; `android/app/build.gradle.kts` reads it into a `release` signing config.
3. Confirm `applicationId = "com.eimsky.dumpster"`.
4. Build:
   ```sh
   flutter build appbundle --release --dart-define=TILE_URL=<production tile url>
   ```
5. Upload `build/app/outputs/bundle/release/app-release.aab` to Play Console (internal testing first). Enrol in Play App Signing.

### iOS

1. In Apple Developer, register the bundle id `com.eimsky.dumpster` and create the app in App Store Connect.
2. In Xcode: Runner > Signing & Capabilities, select the team, automatic signing. No push capability is needed in v1 (local notifications only).
3. Build:
   ```sh
   flutter build ipa --release --dart-define=TILE_URL=<production tile url>
   ```
4. Upload `build/ios/ipa/*.ipa` with Transporter or `xcrun altool`; release through TestFlight first.

### Store checklist

- [ ] Production tile provider configured; attribution visible on the map; no OSM public tiles in release builds
- [ ] App icon, adaptive icon, themed icon, splash and notification icon regenerated from `assets/src`
- [ ] Permission texts explain why: camera (report photo), location (move the report pin), notifications (collection reminders)
- [ ] Privacy policy URL; data safety / App Privacy forms (photos and location stay on device in v1)
- [ ] Store listing states that truck positions are simulated, or the live feed is in place
- [ ] Debug menu and gallery screen are excluded from release (`kDebugMode`)
- [ ] `flutter analyze` and `flutter test` clean; release build installed and smoke-tested on one Android and one iOS device
- [ ] Screenshots at the required store sizes; `OFL.txt` shipped for Poppins; open-source licences reachable from Profile
- [ ] Account deletion: "Delete account" clears all local stores (store policy requires a working path)

---

## 11. Known gaps and assumptions

Confirm each with the product owner. Items marked **needs a real source** are placeholders in v1.

| # | Assumption / gap | Effect in v1 | What resolves it |
|---|---|---|---|
| 1 | The collection calendar is not in the route file | `schedule.json` placeholder | **Needs a real source**: council calendar per ward |
| 2 | Trip order (which roads a truck visits, in what order) is not in the route file | `trips.json` for MTK day shift; other wards follow `routeIds` order | **Needs a real source**: operator trip plans |
| 3 | No live truck positions | `SimulatedTruckSource` | **Needs a real source**: vehicle GPS feed (recipe 6.5) |
| 4 | No backend and no sign-in | Local demo user; reports, read state and reminders stay on the device; reports are not actually sent to the council | Backend + auth; `ReportsRepository` API implementation |
| 5 | 20 council roads have no survey data | Selectable as an address; show "Tracking not available for this road yet" | Survey the roads, re-run the build tool |
| 6 | Stops are only numbered ("S01") | UI shows road names, never stop names | Named stops in the survey |
| 7 | 13 routes have no shift tag | Treated as day shift | Confirm shifts with the operator |
| 8 | Map tiles | Public OSM server in development only | Production tile provider or self-hosted tiles via `--dart-define` |
| 9 | Sinhala and Tamil are machine-translated | Shipped in `si.json` and `ta.json`; letters come from the phone's fonts | Native-speaker review; optionally bundle Noto Sans Sinhala / Tamil |
| 10 | Light theme, portrait, phones only | No dark theme or tablet layout | Later version |
| 11 | Only the evening-before reminder is a scheduled local notification | The other three reminders are stored and fired by the simulator while the app runs | Server push tied to the live feed |
| 12 | "3 neighbours reported..." card and seed alerts are sample content | Static config | Backend |
| 13 | The look follows `CMC One.pdf`, not the original prototype: no pinned address header. The navigation bar floats again (changed 13 Dec 2026 at the owner's request) | Differs from the design system's docked bar | Owner's decision |
| 14 | `deriveStatus` decision order (none, completed, delayed, approaching, scheduled) and the ETA formula are covered by tests, but were written from the plan, not checked line by line against the prototype's `renderVals()` | Possible state mismatches | Compare with the prototype |
| 15 | `tool/build_routes.dart` was written during this build because the plan's tested script was not in the folder | Output matches the plan's figures (8 wards, 101 routes, 20 unsurveyed, 66 KB) | Compare with the original script if it is found |
| 16 | iOS has never been built or run | Icons, launch screen and `Info.plist` are configured but unverified | A Mac with full Xcode and CocoaPods |
| 17 | Photo upload is simulated; "Delete account" only clears the local stores; the "route has started" reminder is stored but never fired | Demo behaviour | Backend |
| 19 | Past days in Schedule show a "Past" chip, with no collected / missed history | No history data | Backend |
| 20 | Not checked: text scale 1.3, screen reader, measured contrast ratios, notification delivery, camera and location permission flows | Unknown | Phase 7 hardening on real devices |
| 21 | CMC One design system, not built: dark theme, the two high-contrast themes, the Pastel colour style, the app's own text-size stops with bold and wider spacing, onboarding and log-in screens, the services grid | Light theme and the garbage-collection screens only. `AppColors` are constants, so theming needs them moved behind a palette object read from context | Later phase |
| 22 | The CMC One logo, illustrations, banners and skyline were listed in the PDF but their files were not supplied | Placeholder launcher icon and splash (truck glyph); the three empty-state drawings are this repo's own | Supply `assets/Logos`, `Illustrations`, `Banners` |
| 23 | The design system says map tiles come from Mapbox | Decided 16 Dec 2026: no Mapbox anywhere. Every map draws OpenStreetMap data: the 2D maps from `TILE_URL` (the public OpenStreetMap server in debug), the Track and fleet maps from OpenFreeMap (OpenStreetMap vector tiles) through MapLibre, an open-source renderer that never contacts Mapbox. The one exception is the Satellite style (Esri imagery), since OpenStreetMap has no imagery | Release builds need an OpenStreetMap tile host of their own (`TILE_URL`): the public server's usage policy does not allow an app's traffic |
| 24 | "No back arrow or close button" is applied to pushed screens. The report flow keeps one round close button as its header action, because a full-screen flow on iOS has no system Back. On iOS there is no way from step 2 back to step 1 except closing | Deviation, and an iOS gap | Decide with design |
| 25 | "Pressed: the scale plus the platform ripple": no ripple is drawn | Scale only | Add if wanted |
| 26 | In the delayed state the road line marks the truck's road "Last seen here" although the signal is live | Wording | Add a "delayed" phase to the road line |
| 27 | Sinhala and Tamil strings are machine translations | All three languages ship and switch live (section 6.4) | Native-speaker review |

---

## 12. Build phases and acceptance checks

Work one phase at a time. At the end of each: `dart format .`, `flutter analyze`, `flutter test`, run the app, update this guide, report what was built, verified and left open.

| Phase | Deliver | Accept when |
|---|---|---|
| 0 Plan | `docs/PLAN.md`: screen and state inventory, widget inventory mapped to prototype regions, config file list, string key list, open questions | Every prototype screen and state is in the inventory |
| 1 Foundation | Project, lints, tokens, Poppins, `AppText`, `AppIcon`, `AppButton`, `AppChip`, `AppCard`, `Pressable`, `AppScaffold`, string table, icon and splash | App launches as `com.eimsky.dumpster` showing a token / type / icon gallery |
| 2 Data | Build tool output, models, five repositories, four stores, `SimulatedTruckSource`, `deriveStatus` + tests | Tests pass; a debug screen lists wards, MTK routes and a live simulated status |
| 3 Navigation and motion | Router, `TabShell`, `BottomTabs`, empty screens with real headers, all transitions, toast host, reminders sheet host | Every route reachable; transitions match section 7; reduced motion and Android back behave |
| 4 Home and Schedule | Section registry, `StatusHero`, `RoadLine`, `WeekStrip`, notices, report card, Schedule | All home states selectable from the debug menu and matching the prototype; tapping a day opens Schedule on it |
| 5 Track | `RouteMap`, markers, trip sheet, follow mode, live and stale states | Truck moves smoothly on real MTK geometry; sheet drag holds 60 fps in profile mode; stale state matches |
| 6 Report, Alerts, Reminders, Profile | Report landing and flow with camera / gallery and persistence; alerts; reminders with local notification; profile with address search and language control | A new report appears on the landing page, on Home and as an alert; the evening reminder fires |
| 7 Hardening and guide | Loading / empty / error states, `Semantics`, 1.3x text check, performance pass, golden tests, this guide completed | Release builds run on Android and iOS; the "not checked" items in the status note and section 11 are closed |

### Definition of done

- Runs on Android and iOS as `com.eimsky.dumpster`.
- Every prototype screen and state exists and matches in layout, copy and colour, with Poppins and Lucide.
- No raw colours, text styles or road names in widgets; `flutter analyze` and `flutter test` clean.
- Route data flows only through the build tool and repositories.
- Transitions match section 7; performance meets section 9 on a real device.
- All image assets regenerate from `assets/src` with one command.
- A new developer can set up, extend and release the app from this guide alone.

## Nearest ward and route (added 2026-12-12)

The app reads the phone's location and shows the collection route and ward closest to it.

- **Lookup:** `RoutesRepository.nearest(point, limit)` in `lib/data/routes_repository.dart`. It measures the distance from the point to each surveyed route's line (to the segments, not only the stops) and returns the closest routes with their ward. Wards are searched nearest first by bounding box, so distant ward files are usually not read.
- **Location:** `LocationService` in `lib/data/location.dart` (`locationServiceProvider`). It waits 10 seconds for a fresh fix, then falls back to the last known position. The report flow's "move pin" uses the same service.
- **State:** `nearbyProvider` in `lib/features/nearby/providers.dart`. Phases: idle, locating, found, outside, denied, off, failed. The app looks on its own only if the permission is already granted; otherwise it waits for "Use my location".
- **Schedule layout (13 Dec 2026), after Home:** the title over the skyline (`widgets/skyline_backdrop.dart`, shared with Home's header), the month and week strip, or with `AppSettings.monthSchedule` (off by default, Profile > Garbage collection > Monthly schedule) the whole month (`MonthGrid`, 22 Dec 2026: Home's day capsules, a week to a row, arrows to the months beside it, the legend under it), the selected day on the deep green `StatusHero` card (`schedule/day_card.dart`: the waste type as the headline, the day and window, what belongs in it, Remind me and a second action), the holiday change as a notice card, then "This week" as a titled list with the selected day's row tinted.
- **Home layout (13 Dec 2026):** header (`address_header.dart`): a time-of-day greeting with the first name, the Alerts bell with its unread count beside it, today's date, and the Colombo skyline behind them on the right (`widgets/skyline_backdrop.dart` → `widgets/animated_skyline.dart`: `assets/illustrations/skyline_day.svg` by day, `skyline_night.svg` by night, with a collection truck (`skyline_truck_day.svg`/`skyline_truck_night.svg`, `skyline_truck_wheel.svg`) driving along its road on a 12 s loop, animated in Flutter because flutter_svg does not play SVG animation; no truck under Reduce motion; Schedule, Report and Profile share it through `SkylineHeader`). Sections in `home.json`: `search` (`sections/search_section.dart`: a bar showing the current collection address, or the placeholder "Find your road" when none is set, and a round search button; it opens the road search), the status card (`widgets/status_hero.dart`: in the colours of the collection's state (`StatusLook`) with the skyline faint (20%) along its foot; the headline with today's waste type as plain text beside it, a line, the progress bar (`TripBar`) when it is out, one sentence in a panel with the expected time beside it while the truck is approaching, then a lime main action and an outlined second action; last, under a line, the next collection (day, waste type, window), which opens Schedule; while the truck is approaching the card shows the skyline drawing full-width along its bottom edge, very faint (12%) under the sentence (which then has no panel), in place of the road, has no buttons (tapping it opens Track) and its headline counts down in minutes and seconds through `widgets/eta_countdown.dart`, as does the first card on the map card), `mapCard` (`sections/map_card_section.dart`: a still map around the address, and the next three collections as small cards from `upcomingCollectionsProvider`), `places` (`sections/places_section.dart`: the collection addresses side by side from `placesProvider`, the one in use first (light green, "In use"; shown even when it was never saved, as "Home"), then a New place card. Tapping another place makes it the address in use (`ProfileStore.useAddress`), so the schedule, tracking and alerts follow it; the pencil, or tapping the place in use, opens it to edit. Changing the address in Profile, Nearby or a route page moves the place in use with it (`AddressesStore.moveInUse`)), `noticesTips` (`sections/tips_section.dart`: the title "Notices & tips", the council notices, then a row of six same-width tip cards picked at random from the 500 in `assets/data/tips.json`, each with a faint drawing for its topic), my reports, nearest to you. The week strip, the map card and Nearest to you are no longer on Home (section types `weekStrip`, `mapCard` and `nearYou` are still registered, so adding a line to `home.json` brings one back). The road line (`roadLine`) is no longer on Home (21 Dec 2026): the list of roads is on Track's sheet. Its section type stays available to `home.json`. "This week" (`weekStrip`) is under the status card (21 Dec 2026): the days as the same capsules as on Schedule, today filled, a dot for each day's waste type and the legend; a day opens Schedule on it, "Full schedule" opens Schedule.
- **Delay on the trip bar (22 Dec 2026):** a late truck keeps its `TripBar` (Home, Track's card and sheet): green for the way done, then an amber stretch for the delay, then the way left. The stretch is `tripDelayShare`: the share of the time from the first planned start to the end of the new window that was lost, on the way that is left. Track's map marks the same stretch on the route (`tripDelayPath`): a wider amber line with a dark edge.
- **Simple mode (21 Dec 2026):** `AppSettings.simpleMode`, off by default, switched on `/profile/simple` (Profile > App). Home is built from `home_simple.json`: the status card without buttons, `readAloud`, then `simpleActions`, one large row with a Lucide icon for each main task (follow the truck only while there is one). The rows follow the day (`simpleActionOrder`): the state's primary and secondary action from `homeStates` first, then collection days, reminders and the missed-collection report; so following the truck leads while it is out, and the report leads once it has passed. The header has no skyline, text is 15% larger on top of the chosen size, the bottom bar shows names, and Track is not on it. The status card is the full Home's `StatusHero` with `large` (text 12% larger again, a thicker bar, more room) and without buttons, since the rows under it do the same; while the truck is on its way it opens Track. Schedule shows `SimpleSchedule` instead of the week: the next three collections as large cards (today's follows its state; the bin of the waste type is a large faded decoration in the corner), the holiday change, and one reminders button. Report shows four topics (`simpleTopics`) as large rows instead of the grid.
- **Simple mode, more (22 Dec 2026):** *Read it to me* (`ReadAloudButton`, `speaker.dart`, flutter_tts) reads today's state in two plain sentences (`simpleWords`) with the phone's own voice; a phone without a voice for the language says so. *Truck is near* (`near_alert_screen.dart`, `/near`): the near alert also fills the screen, over any page (listened to in `main.dart`), vibrates, and closes once the truck has been; it follows the Truck is near switch, works while the app is running, and the notification makes the sound. *Report with a photo* (`photo_report_screen.dart`, `/report/photo`): the camera opens at once, then topic and Send; address and time are filled in. *Call the council* opens the dialer (`dialer.dart`, url_launcher) with `callNumber` from `profile.json`; **it is empty until the council's number is given**, and the row says so.
- **Home:** section type `nearYou` in `assets/config/home.json` renders `NearbyCard`: route, ward, distance, next collection in that ward, two more nearby routes, and "Use as my address".
- **Address search:** with an empty query it shows "Use my location", then the three nearest routes.
- **Outer bound (covered areas only):** `tool/build_routes.dart` writes a `boundary` ring for each ward into `assets/data/index.json`: the convex hull of that ward's surveyed paths and stops, pushed out by `_coverMarginM` (60 m). `RoutesRepository.covering(point)` returns the wards whose ring contains the point. A position counts as covered only inside a ring; inside, the card lists only routes of covered wards. Outside every ring the card names the single closest route, says you are outside the areas we collect from, and does not offer the address.
- **On the map:** `coverageProvider` feeds the rings to `RouteMap(coverage:)`, drawn as a leaf-green outline with a light fill under the route.
- **Limits of the bound:** it is derived from the survey, not an official ward boundary. A convex hull covers gaps between roads, and neighbouring wards overlap. Replace the rings with council boundary polygons when they are available.
- **Tests:** `test/data_test.dart` (group "nearest route") and `test/nearby_test.dart`.
- **Limits:** the 20 unsurveyed roads have no geometry and can never be the nearest. The location is read once per request, not followed. Alerts still follow the saved address, not the phone.
- **Screenshots:** not in the current set (`docs/index.html`); Nearest to you is no longer on Home.

## Saved map: tile caching (added 2026-12-12)

Map tiles are written to the phone the first time they are shown and read from there afterwards.

- **Where:** `MapTileCache` in `lib/features/track/route_map.dart` configures flutter_map's built-in cache. Settings come from `MapCacheSettings` (`lib/data/map_cache.dart`), resolved in `bootstrap()` and exposed as `mapCacheSettingsProvider`.
- **Folder:** `<app support>/map/fm_cache`. The OS does not clear it on its own, unlike the package default (the OS cache folder). The old default folder is deleted at startup.
- **Size cap:** `TILE_CACHE_MB`, default 200. The package trims the oldest tiles when the app starts.
- **Freshness:** `TILE_CACHE_DAYS`, default 14. A saved tile is shown without contacting the server for that long; 0 follows the server's cache headers. Check the tile provider's terms before raising it.
- **Keys and tokens:** `stableTileUrl` removes `access_token`, `key`, `token` and similar query parameters before a tile is named, so a rotated key keeps the cache usable.
- **In memory:** `keepBuffer: 4`, and failed tiles are asked for again when they scroll back into view.
- **Profile:** the "Saved map" row shows the size (`mapCacheBytesProvider`) and clears it on tap. "Delete account" clears it too.
- **Limits:** only areas already viewed are saved; nothing is downloaded ahead of time (bulk download is against the OpenStreetMap tile policy and needs a provider that permits it). A tile older than the freshness window is not shown without a connection.
- **Tests:** `test/data_test.dart`, group "map cache".

## 3D map on Track (added 2026-12-13)

Track draws its map with MapLibre (`maplibre ^0.4.1`): the view opens tilted 40°, buildings stand up, two fingers turn and tilt it. The Home card and the address form keep the flat `flutter_map` preview.

- **Where:** `RouteMap` in `lib/features/track/route_map.dart`. The route, the ward outlines and the stop dots are map layers; the home pin and the truck are widgets (`WidgetLayer`). `TruckMarker(viewBearing:)` picks the truck picture for the map's rotation. A north button appears while the map is turned.
- **What it draws:** `map3d(style)` in `lib/config/map_styles.dart`. Light and dark are the app's own map, written in `lib/config/map_document.dart` (23 Dec 2026): 17 layers of OpenMapTiles data in quiet greys, with ground, green, water, streets and their names, and no shops, bus stops, road numbers or footpaths, so the trip is the strongest thing on it. Its colours are the two `_Ink` sets at the top of that file. Standing buildings are pale and drawn only while the map is tilted (`showBuildings`). Streets, Outdoors and Satellite are the same tile pictures as the flat map, laid flat, with grey buildings from a vector tile set standing on them.
- **Build settings:** `MAP_VECTOR_URL` (the vector tiles of the app's own map, default `https://tiles.openfreemap.org/planet`), `MAP_KEEP_STYLE_URL` (a style document that uses the same tiles and letters, needed by the engine to download an area ahead of time), `MAP_STYLE_URL` and `MAP_STYLE_URL_DARK` (a provider's style to draw instead of the app's own; empty by default, and tuned by `tuneMapStyle`), `MAP_STYLE_ATTRIBUTION`, `MAP_BUILDINGS_URL` (default `https://tiles.openfreemap.org/planet`; empty = no buildings on the picture styles). OpenFreeMap needs no key. `TILE_URL` and the `TILE_URL_*` settings still feed the previews and the picture styles.
- **Map buttons:** down the right edge (`_Controls` in `route_map.dart`): 3D or flat (`AppSettings.map3d`), zoom in, zoom out, the automatic camera, and north while the map is turned.
- **Automatic camera:** the camera button opens a sheet: Off, Follow truck, Drive view (behind the truck, turning with it), Truck and my address (both kept in view). The choice is saved (`AppSettings.autoCamera`); the locate button and the sheet's Follow tile switch it on and off; moving the map by hand switches it off.
- **Zoom:** this map's zoom levels are one less than the flat map's for the same view.
- **No connection:** the map engine keeps what it has shown in `maplibre_native.db` (app support folder), capped at `TILE_CACHE_MB`. Profile's "Saved map" row counts it and clears it with the preview tiles (`Map3dCache`). `TILE_CACHE_DAYS` does not apply to it: it follows the server's headers. If the style has not loaded 4 s after a failed request (nothing kept on the phone), the trip is drawn on plain ground and the style is tried again after 20 s.
- **Kept ahead of time:** `mapPrefetchProvider` (`lib/features/track/map_prefetch.dart`, watched by Home and Track) downloads the vector map around today's trip once (`Map3dCache.keep`: the trip's bounds plus about 550 m, zoom 11 to 16, as an offline region). Track then draws from the phone at once, also with no connection. An earlier trip's area is deleted; "Saved map" in Profile clears it. Picture styles (Streets, Outdoors, Satellite) are not downloaded ahead; they are kept as they are viewed.
- **Accuracy:** the route, ward outlines and stops lie under the style's building layer (`MAP_STYLE_BUILDINGS_LAYER`, default `building-3d`), so buildings in front hide them. The truck glides along the trip's roads between fixes (`TrackScreen._onGlide`), not straight across corners; its picture is the one drawn for the camera's lean (flat, 3D or drive view), it is a little larger close up, and its pulse lies flat on the road.
- **Drawing less (23 Dec 2026):** the truck's glide moves 30 times a second, not at the screen's rate (`_glideStep`), as the map is drawn again for each step while the camera follows. On the fleet map, positions are passed on every 4 s when zoomed out (below zoom 14), other trucks' routes show only close up (from zoom 13.5), and the user's own and the picked truck's always. The flat previews soften the light map's pictures with a colour filter (`_Ground` in `map_preview.dart`).
- **Trip sheet:** built from Home's parts (`trip_sheet.dart`): the live chip, then `StatusHero` (`_TripHero`: countdown, progress bar, the sentence with the expected time, and its two buttons as Follow truck and Notify me), a truck row on an `AppCard`, and the roads in an `AppCard` under a `SectionLabel`. `EtaBlock` is gone.
- **Platforms:** Android 7.0 (API 24) with OpenGL ES 3.0; iOS 15, Swift Package Manager only (not yet built on iOS).
- **Tests:** the map engine does not run in widget tests; the Track test passes with the map blank.

