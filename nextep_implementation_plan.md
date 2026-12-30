# NextEp — Flutter Implementation Plan

## 1. Product & Architecture Overview
- **App Name:** NextEp
- **Goal:** A TV Time–inspired, local-first TV show and movie tracker published free on Google Play with zero backend hosting costs.
- **Core Stack:** Flutter (Dart), local-first database (`drift` or `isar`), `dio` / `http` for metadata APIs, `riverpod` or `bloc` for state management.
- **Metadata Providers:** TMDB API (primary movies & TV) and/or TheTVDB API v4 (with visible attribution and link back in the About screen).
- **Backup Strategy:** One versioned `nextep_backup.json` schema shared across:
  1. **Google Drive (`appDataFolder`):** Hidden app-private backup via Google Sign-In (`googleapis` / `google_sign_in`).
  2. **Dropbox (App Folder):** User-scoped `/Apps/NextEp/nextep_backup.json` backup via PKCE OAuth + Content API.
  3. **Local File Export/Import:** Offline `.json` save/restore via system file picker.

## 2. Visual System — Misty Seafoam & Pebble Gray
Support **Light**, **Dark**, and **System** modes via `ThemeData` (Material 3):
- **Light:** Primary `#7DA8A2`, Primary Container `#EAF3F1`, Secondary `#9BC4BE`, Background `#F6F9F8`, Surface `#FFFFFF`, Text `#182120`, Muted `#5A6B68`, Outline `#D0DCD9`.
- **Dark:** Primary `#9BC4BE`, Primary Container `#283A38`, Secondary `#7DA8A2`, Background `#182120`, Surface `#222E2C`, Text `#EEF5F5` / `#EAF3F1`, Muted `#A7B8B5`, Outline `#3E4F4C`.

## 3. Data Model & Backup Schema
- **Tables / Collections:**
  - `shows`: `localId`, `source` (`tmdb` | `tvdb`), `externalId`, `title`, `overview`, `posterPath`, `status` (`watching` | `completed` | `on_hold` | `dropped`), `lastSyncedAt`
  - `episodes`: `localId`, `showLocalId`, `seasonNumber`, `episodeNumber`, `title`, `airDate`, `watched`, `watchedAt`
  - `backup_state`: `provider`, `lastBackupAt`, `lastRestoreAt`, `remoteFileId`
- **Backup JSON Contract (`nextep_backup.json`):**
  - Include `schemaVersion`, `exportedAt`, `appVersion`, `shows`, and `episodes` (keyed by `source + externalId` so restores survive local ID changes).

## 4. Phase-by-Phase Build Plan

### Phase 1 — Foundation & Theme
- Initialize the **NextEp** Flutter project with `flutter_riverpod` (or `bloc`), `go_router`, and `drift` (recommended for clean SQL migrations and relational queries).
- Implement `AppTheme` with Misty Seafoam light/dark schemes and persisted theme mode preference.
- Configure API keys via `--dart-define` / build flavors (never commit secrets).

### Phase 2 — Metadata Layer & Local Cache
- Build `MetadataRepository` with caching and rate-limit handling.
- Map TV seasons/episodes and movie entries into normalized local records.
- Add an **About & Attributions** screen with required provider credits.

### Phase 3 — Core Screens
1. **Up Next:** Unwatched aired shows, 1-tap episode check-off, season completion bars.
2. **Discover:** Search TV/movies, inspect seasons, add/remove from library.
3. **Calendar:** Upcoming air dates grouped by day (works offline from cached episodes).
4. **Library:** Status filters (`Watching`, `Completed`, `On Hold`, `Dropped`) and search.
5. **Settings & Backup:** Theme toggle, backup provider cards, manual backup/restore triggers, attribution links.

### Phase 4 — Shared Backup Engine & Cloud Providers
- Define `CloudBackupProvider` interface: `signIn()`, `signOut()`, `uploadBackup(File)`, `downloadLatestBackup()`, `getLastBackupMetadata()`.
- Implement `LocalFileBackupProvider` first to validate import/export edge cases.
- Implement `GoogleDriveBackupProvider` using `appDataFolder` scope.
- Implement `DropboxBackupProvider` using PKCE OAuth + App Folder upload/download endpoints.
- Handle conflict resolution (show timestamp, show count, and episode count confirmation before overwriting local data).

### Phase 5 — QA & Play Store Release
- Test offline mode, large watchlists, schema migration, and full backup → wipe → restore round-trips.
- Prepare Privacy Policy covering local storage, optional Google Drive `appDataFolder`, and optional Dropbox App Folder backups.
- Complete Google Play Data Safety declarations and release an internal testing track first.

## 5. Definition of Done (MVP)
- Zero backend server required.
- Full watch/unwatch tracking works offline.
- Round-trip restore succeeds for Local JSON, Google Drive, and Dropbox with zero data loss.