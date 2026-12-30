<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/branding/nextep_banner_dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/branding/nextep_banner_light.png">
    <img alt="NextEp by FEMAG — Local-first TV show and movie tracker" src="assets/branding/nextep_banner_light.png" width="100%">
  </picture>
</p>

<h1 align="center">NextEp</h1>

<p align="center">
  <strong>A local-first TV show &amp; movie tracker by FEMAG — zero backend servers, full offline tracking, and portable cloud backups you own.</strong>
</p>

---

## Overview

**NextEp** is a TV Time–inspired mobile application built with **Flutter** for Android and iOS. All watch history, episode progress, and cached metadata live locally on your device first, with optional user-owned backups (`nextep_backup.json`) across **Google Drive (`appDataFolder`)**, **Dropbox (App Folder)**, or **local JSON export/import**.

## Planned Features

- **Up Next Queue** — Unwatched aired episodes, 1-tap episode check-offs, and season completion progress bars.
- **Discover** — Search TV shows and movies via TMDB / TheTVDB v4, inspect seasons and episodes, and add titles to your library.
- **Offline Calendar** — Upcoming air dates grouped by day, powered by cached local episode schedules.
- **Library** — Filter tracked titles by *Watching*, *Completed*, *On Hold*, or *Dropped*, with instant local search.
- **Own-Your-Data Backups** — Single versioned `nextep_backup.json` schema shared across Local File, Google Drive (`appDataFolder`), and Dropbox (PKCE OAuth App Folder).
- **Misty Seafoam & Pebble Gray Theme** — Calm Material 3 Light, Dark, and System themes with persisted preference.

## Tech Stack

| Layer | Technology |
| --- | --- |
| Framework | Flutter (Dart 3) |
| State Management | `flutter_riverpod` |
| Navigation | `go_router` (`StatefulShellRoute`) |
| Local Database | `drift` + `drift_flutter` (SQLite) |
| Preferences | `shared_preferences` |
| Metadata Providers | TMDB API &amp; TheTVDB API v4 |

## Getting Started

### 1. Prerequisites
- Flutter SDK (`>= 3.44`) &amp; Dart SDK (`>= 3.12`)
- Android Studio / Xcode for mobile emulators or devices

### 2. Configure API Keys (Never Commit Secrets)
Copy the template environment file and add your own API keys:

```bash
cp config/env.example.json config/env.dev.json
```

`config/env.dev.json` is gitignored and supports:

```json
{
  "APP_FLAVOR": "dev",
  "TMDB_API_KEY": "",
  "TMDB_READ_ACCESS_TOKEN": "",
  "TVDB_API_KEY": "",
  "DROPBOX_APP_KEY": ""
}
```

### 3. Install Dependencies &amp; Run

```bash
flutter pub get
dart run build_runner build
flutter run --dart-define-from-file=config/env.dev.json
```

### 4. Analyze &amp; Test

```bash
flutter analyze
flutter test
```

## Project Structure

```text
assets/branding/          # Light & dark NextEp logos and banners (SVG + PNG)
config/                   # env.example.json template (local env.*.json gitignored)
lib/
  app/                    # Root MaterialApp & GoRouter shell
  core/
    config/               # Typed --dart-define AppConfig & AppFlavor
    database/             # Drift AppDatabase & tables (shows, episodes, backup_state)
    preferences/          # SharedPreferences provider
    theme/                # Misty Seafoam & Pebble Gray Light/Dark Material 3 theme
  features/               # Feature modules: shell, up_next, discover, calendar, library, settings
```

## Roadmap

- [x] **Phase 1 — Foundation &amp; Theme:** Flutter project, Riverpod, GoRouter 5-tab shell, Drift schema, Misty Seafoam Light/Dark theme + persistence, and `--dart-define` config.
- [ ] **Phase 2 — Metadata Layer &amp; Local Cache:** TMDB / TheTVDB API clients, `MetadataRepository`, normalized caching, and About &amp; Attributions screen.
- [ ] **Phase 3 — Core Screens:** Up Next, Discover, Calendar, Library, and Settings UI.
- [ ] **Phase 4 — Shared Backup Engine:** Local JSON, Google Drive (`appDataFolder`), Dropbox App Folder, and conflict-safe restore flow.
- [ ] **Phase 5 — QA &amp; Play Store Release:** Offline/migration testing, Privacy Policy, and Play Store Data Safety release.

## Attributions

NextEp uses TV show and movie metadata provided by **TMDB** and **TheTVDB**. This product uses the TMDB API but is not endorsed or certified by TMDB.

---

<p align="center">Built by <strong>FEMAG</strong></p>
