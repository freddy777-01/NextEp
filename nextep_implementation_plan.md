# NextEp — Flutter Implementation Plan

## 1. Product & Architecture Overview
- **App Name:** NextEp
- **Goal:** A TV Time–inspired, local-first TV show and movie tracker published free on Google Play with zero backend hosting costs.
- **Core Stack:** Flutter (Dart), local-first database (`drift` or `isar`), `dio` / `http` for metadata APIs, `riverpod` or `bloc` for state management.
- **Metadata Providers:** TMDB API (primary movies & TV) and/or TheTVDB API v4 (with visible attribution and link back in the About screen).
- **Backup Strategy:** One versioned backup schema packaged in a custom **`.nextep`** container (`nextep_backup.nextep` — `NXEP` header + gzipped JSON + optional passphrase-based AES-256-GCM zero-knowledge encryption) shared across:
  1. **Google Drive (`appDataFolder`):** Hidden app-private backup via Google Sign-In (`googleapis` / `google_sign_in`).
  2. **Dropbox (App Folder):** User-scoped `/Apps/NextEp/nextep_backup.nextep` backup via PKCE OAuth + Content API.
  3. **Local File Export/Import:** Offline `.nextep` save/restore via system file picker (plus tap-to-open file association on Android/iOS).

## 2. Visual System — Misty Seafoam & Pebble Gray
Support **Light**, **Dark**, and **System** modes via `ThemeData` (Material 3):
- **Light:** Primary `#7DA8A2`, Primary Container `#EAF3F1`, Secondary `#9BC4BE`, Background `#F6F9F8`, Surface `#FFFFFF`, Text `#182120`, Muted `#5A6B68`, Outline `#D0DCD9`.
- **Dark:** Primary `#9BC4BE`, Primary Container `#283A38`, Secondary `#7DA8A2`, Background `#182120`, Surface `#222E2C`, Text `#EEF5F5` / `#EAF3F1`, Muted `#A7B8B5`, Outline `#3E4F4C`.

## 3. Data Model & Backup Schema
- **Tables / Collections:**
  - `shows`: `localId`, `source` (`tmdb` | `tvdb`), `externalId`, `title`, `overview`, `posterPath`, `status` (`watching` | `completed` | `on_hold` | `dropped`), `lastSyncedAt`
  - `episodes`: `localId`, `showLocalId`, `seasonNumber`, `episodeNumber`, `title`, `airDate`, `watched`, `watchedAt`
  - `backup_state`: `provider`, `lastBackupAt`, `lastRestoreAt`, `remoteFileId`
- **Backup Contract (`nextep_backup.nextep`):**
  - Binary container (`NXEP` magic bytes + format version + flags + gzipped payload, with optional user-passphrase AES-256-GCM encryption) wrapping versioned JSON containing `schemaVersion`, `exportedAt`, `appVersion`, `shows`, and `episodes` (keyed by `source + externalId` so restores survive local ID changes).

## 4. Phase-by-Phase Build Plan

### ✅ Phase 1 — Foundation & Theme
- [x] Initialize the **NextEp** Flutter project with `flutter_riverpod`, `go_router`, and `drift` (recommended for clean SQL migrations and relational queries).
- [x] Implement `AppTheme` with Misty Seafoam light/dark schemes and persisted theme mode preference.
- [x] Configure API keys via `--dart-define` / build flavors (never commit secrets).

### ✅ Phase 2 — Metadata Layer & Local Cache
- [x] Build `MetadataRepository` with caching and rate-limit handling.
- [x] Map TV seasons/episodes and movie entries into normalized local records.
- [x] Add an **About & Attributions** screen with required provider credits.

### ✅ Phase 3 — Core Screens (TV Time–Inspired 5-Tab Layout)
- [x] **Shows (`WATCH LIST` | `UPCOMING`):** Unwatched aired shows, 1-tap episode check-off with Undo, season completion bars, status filters, and offline upcoming episodes.
- [x] **Movies (`WATCH LIST` | `UPCOMING`):** Movie watch list with 1-tap watched toggle, favorites, status filters, and upcoming movie releases.
- [x] **Explore:** TV Time–inspired minimal search bar, Misty Seafoam category pills (`DISCOVER`, `MOVIES`, `TV SHOWS`, `UPCOMING`, `TOP RATED`), detail screen, and season inspection.
- [x] **Calendar:** Unified offline upcoming air dates & movie releases grouped by day (plus past 7 days toggle).
- [x] **Profile:** Local watch stats, searchable Library access, Theme toggle, backup provider preview cards, environment status, and About & Attributions link.

### ✅ Phase 3.5 — Local Release Reminders & Notifications
- [x] Add on-device local notifications (`flutter_local_notifications` + `timezone`) with zero backend servers.
- [x] Schedule **1-day-before** ("near release") and **release-day** reminders for Watch List TV episodes and unreleased movies, skipping dropped or already-watched items.
- [x] Auto-sync reminders whenever the Watch List changes, with Profile controls (toggles, custom times, Android 13+ permission handling, and test notification) and tap-to-open detail navigation.

### ✅ Phase 3.6 — Discovery Polish, Handwriting Splash, Confetti Celebrations, Wishlist Flow & Granular Notifications
- [x] **Upcoming Movies by Time Window:** Filter upcoming movies in Explore (`UPCOMING`) and the full-screen Upcoming feed by *All Upcoming*, *Next 7 Days*, *This Month*, *Next Month*, and *Next 2 Months*, displaying exact release dates on cards.
- [x] **Favorite Genres & "You May Like":** Local-first hybrid genre preferences (explicit Profile/Explore picker + Drift v3 `genreIds` learned from Watch List/Favorites) powering `Movies You May Like` and `Shows You May Like` carousels & paginated feeds.
- [x] **Playful Animated Splash Screen:** Adaptive Light/Dark Misty Seafoam launch overlay with elastic Concept A logo pop, `NextEp • BY FEMAG`, and smooth **Dancing Script** handwriting reveal of `"Never miss the next episode"` (tap-to-skip).
- [x] **TV Time–Style Confetti Burst + Sound:** Custom particle burst (stars, wavy ribbons, diamonds, bars, dots) + bundled celebration chimes on Movie Watched, TV Season Completed, and TV Series Completed (grand burst + fanfare), with independent Profile toggles.
- [x] **Direct Wishlist/Watched Actions, 3-Tab Flows & Unwatched Favorites Spotlight:** Side-by-side `Wishlist` & `Mark Watched` buttons, immediate Heart ❤️ (favorites into Wishlist without false completion), instant season/episode checkboxes on untracked shows, 3-tab `Movies` (`WISHLIST | WATCHED | UPCOMING`) & `Shows` (`WATCHING | WISHLIST | UPCOMING`), and zero-setup built-in "Waiting in Your Favorites" spotlight card with 5-day cadence & 7-day snooze.
- [x] **Granular Notification Type Switches:** Independent Profile toggles for TV Episodes (1 Day Before, Airs Today), Movies (1 Week Before, 1 Day Before, Out Today), and Weekly Watch List Digest, backed by full planner and UI tests.

### ✅ Phase 4 — Shared Backup Engine & Cloud Providers
- [x] Define `CloudBackupProvider` interface: `signIn()`, `signOut()`, `uploadBackup(File)`, `downloadLatestBackup()`, `getLastBackupMetadata()`.
- [x] Implement `LocalFileBackupProvider` first to validate `.nextep` import/export edge cases (custom `NXEP` container + gzip + optional AES-256-GCM zero-knowledge passphrase encryption).
- [x] Implement `GoogleDriveBackupProvider` using `appDataFolder` scope (`google_sign_in` + Drive v3 REST API).
- [x] Implement `DropboxBackupProvider` using PKCE OAuth (`flutter_web_auth_2` + `nextep://auth/dropbox`) + App Folder upload/download endpoints.
- [x] Handle conflict resolution (show backup timestamp, TV show count, movie count, and watched episode count vs. current device, with **Merge** vs. **Replace** confirmation before overwriting local data).
- [x] Hide the Profile **Environment** section automatically in production/release builds (`kDebugMode && !config.isProd`).

### Phase 5 — Distribution, QA & Store Release
- [x] Migrate permanent Android/iOS Application ID to `com.femag.nextep` and configure `android/key.properties` release signing + R8/ProGuard rules.
- [x] Split Android into `direct` (GitHub Releases with automatic update checks, SHA-256 verification & 1-tap in-app APK installer) and `store` (zero `REQUEST_INSTALL_PACKAGES` for Google Play, Samsung Galaxy Store, Uptodown, Huawei AppGallery, and Amazon Appstore) flavors.
- [x] Add automated GitHub Actions release pipeline (`.github/workflows/release.yml`) publishing signed `direct` APKs, `store` APK/AAB, and `SHA256SUMS.txt`, plus Android download & Obtainium instructions on GitHub Pages (`docs/index.html`).
- [ ] Test offline mode, large watchlists, schema migration, and full backup → wipe → restore round-trips on physical devices.
- [x] Prepare Privacy Policy covering local storage, optional Google Drive `appDataFolder`, and optional Dropbox App Folder backups (`docs/privacy.html`).
- [ ] Publish v1.0.0 to GitHub Releases + alternative Android stores (Uptodown, Galaxy Store, AppGallery), then Google Play internal track once identity verification completes.

### Phase 6 — Post-v1.0 Polish & Bounded Offline Caching (`v1.1.0`)
- [ ] **Bounded Disk Image Cache & RAM Cap:** Migrate poster/backdrop/cover rendering to a shared `cached_network_image` cache manager (hard cap ~350 images / 21-day expiry ≈ 15–25 MB max) and cap Flutter's in-memory `ImageCache` at 60 MB / 150 bitmaps with exact `memCacheWidth` decoding.
- [ ] **Tracked-Library Offline Detail Fallback:** Fall back from `catalog_cache` to local `shows` + `episodes` SQLite tables in `MetadataRepository.getDetail()` & `getTvSeasonEpisodes()` so any tracked title opens offline even right after restoring a `.nextep` backup.
- [ ] **Stale-While-Offline & Storage Hygiene:** Cache page 1 of *More Like This*, auto-prune `catalog_cache` rows older than 30 days on startup, and add a **Storage & Cache** row in Profile with live cache size + 1-tap safe **Clear Cache**.

## 5. Definition of Done (MVP)
- Zero backend server required.
- Full watch/unwatch tracking works offline.
- Round-trip restore succeeds for Local `.nextep`, Google Drive, and Dropbox with zero data loss.