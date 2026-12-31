import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/discover/data/genre_preferences_provider.dart';
import '../../features/profile/data/profile_cover_provider.dart';
import '../celebrations/celebration_preferences.dart';
import '../database/app_database.dart';
import '../database/tables/backup_state_table.dart';
import '../notifications/notification_preferences.dart';
import '../theme/theme_mode_provider.dart';
import 'backup_models.dart';
import 'nextep_backup_codec.dart';

/// Orchestrates exporting local Drift + SharedPreferences data into `.nextep`
/// containers and restoring them safely with conflict preview.
class BackupEngine {
  BackupEngine({
    required AppDatabase database,
    required SharedPreferences preferences,
    this._codec = const NextEpBackupCodec(),
    this.appVersion = '1.0.0',
    DateTime Function()? now,
  })  : _db = database,
        _prefs = preferences,
        _now = now ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final SharedPreferences _prefs;
  final NextEpBackupCodec _codec;
  final String appVersion;
  final DateTime Function() _now;

  /// Builds a portable [NextEpBackupPayload] from the current local device state.
  Future<NextEpBackupPayload> createSnapshot() async {
    final shows = await _db.getAllShows();
    final episodes = await _db.getAllEpisodes();

    final showById = <int, Show>{for (final s in shows) s.localId: s};

    final showRecords = shows
        .map(
          (s) => BackupShowRecord(
            source: s.source,
            externalId: s.externalId,
            mediaType: s.mediaType,
            title: s.title,
            overview: s.overview,
            posterPath: s.posterPath,
            backdropPath: s.backdropPath,
            releaseDate: s.releaseDate,
            voteAverage: s.voteAverage,
            voteCount: s.voteCount,
            isFavorite: s.isFavorite,
            genreIds: s.genreIds,
            productionStatus: s.productionStatus,
            status: s.status,
            lastSyncedAt: s.lastSyncedAt,
          ),
        )
        .toList();

    final episodeRecords = <BackupEpisodeRecord>[];
    for (final ep in episodes) {
      final parent = showById[ep.showLocalId];
      if (parent == null) continue;
      episodeRecords.add(
        BackupEpisodeRecord(
          source: parent.source,
          showExternalId: parent.externalId,
          seasonNumber: ep.seasonNumber,
          episodeNumber: ep.episodeNumber,
          title: ep.title,
          airDate: ep.airDate,
          watched: ep.watched,
          watchedAt: ep.watchedAt,
        ),
      );
    }

    final prefsMap = <String, dynamic>{
      'themeMode': ?_prefs.getString(ThemeModeController.storageKey),
      'favoriteGenres':
          ?_prefs.getStringList(GenrePreferencesController.genresStorageKey),
      if (_prefs.getString(CelebrationSettingsController.storageKey)
          case final raw?)
        'celebrations': _tryDecodeMap(raw),
      if (_prefs.getString(NotificationSettingsController.storageKey)
          case final raw?)
        'notifications': _tryDecodeMap(raw),
      if (_prefs.getString(ProfileCoverController.storageKey) case final raw?)
        'profileCover': _tryDecodeMap(raw),
    };

    return NextEpBackupPayload(
      schemaVersion: kBackupSchemaVersion,
      exportedAt: _now(),
      appVersion: appVersion,
      shows: showRecords,
      episodes: episodeRecords,
      preferences: prefsMap,
    );
  }

  /// Exports current local data directly into `.nextep` binary bytes.
  Future<({Uint8List bytes, NextEpBackupPayload payload})> exportBytes({
    String? passphrase,
  }) async {
    final payload = await createSnapshot();
    final bytes = await _codec.encode(payload, passphrase: passphrase);
    return (bytes: bytes, payload: payload);
  }

  /// Inspects a `.nextep` file header without decrypting.
  NextEpContainerHeader inspectBytes(Uint8List bytes) =>
      _codec.inspectHeader(bytes);

  /// Decodes a `.nextep` file into a previewable [NextEpBackupPayload] without modifying local data.
  Future<NextEpBackupPayload> decodeBytes(
    Uint8List bytes, {
    String? passphrase,
  }) {
    return _codec.decode(bytes, passphrase: passphrase);
  }

  /// Applies [payload] to the local Drift database and SharedPreferences atomically.
  Future<void> applyRestore(
    NextEpBackupPayload payload, {
    required BackupProviderType provider,
    BackupRestoreMode mode = BackupRestoreMode.replace,
    String? remoteFileId,
  }) async {
    final incomingShows = payload.shows
        .map(
          (s) => ShowsCompanion.insert(
            source: s.source,
            externalId: s.externalId,
            mediaType: Value(s.mediaType),
            title: s.title,
            overview: Value(s.overview),
            posterPath: Value(s.posterPath),
            backdropPath: Value(s.backdropPath),
            releaseDate: Value(s.releaseDate),
            voteAverage: Value(s.voteAverage),
            voteCount: Value(s.voteCount),
            isFavorite: Value(s.isFavorite),
            genreIds: Value(s.genreIds),
            productionStatus: Value(s.productionStatus),
            status: Value(s.status),
            lastSyncedAt: Value(s.lastSyncedAt ?? payload.exportedAt),
          ),
        )
        .toList();

    final episodesByShowKey = <String,
        List<
            ({
              int seasonNumber,
              int episodeNumber,
              String title,
              DateTime? airDate,
              bool watched,
              DateTime? watchedAt,
            })>>{};

    for (final ep in payload.episodes) {
      final key = '${ep.source.storageKey}:${ep.showExternalId}';
      (episodesByShowKey[key] ??= []).add((
        seasonNumber: ep.seasonNumber,
        episodeNumber: ep.episodeNumber,
        title: ep.title,
        airDate: ep.airDate,
        watched: ep.watched,
        watchedAt: ep.watchedAt,
      ));
    }

    await _db.restoreLibrarySnapshot(
      incomingShows: incomingShows,
      episodesByShowKey: episodesByShowKey,
      replaceExisting: mode == BackupRestoreMode.replace,
    );

    await _restorePreferences(payload.preferences);

    await _db.upsertBackupState(
      provider: provider,
      lastRestoreAt: _now(),
      remoteFileId: remoteFileId,
    );
  }

  /// Records a completed backup timestamp for [provider].
  Future<void> recordBackupSuccess({
    required BackupProviderType provider,
    String? remoteFileId,
  }) {
    return _db.upsertBackupState(
      provider: provider,
      lastBackupAt: _now(),
      remoteFileId: remoteFileId,
    );
  }

  Future<void> _restorePreferences(Map<String, dynamic> prefs) async {
    if (prefs.isEmpty) return;

    if (prefs['themeMode'] case final String mode when mode.isNotEmpty) {
      await _prefs.setString(ThemeModeController.storageKey, mode);
    }

    if (prefs['favoriteGenres'] case final List<dynamic> genres) {
      final list = genres.whereType<String>().toList();
      await _prefs.setStringList(
        GenrePreferencesController.genresStorageKey,
        list,
      );
      if (list.isNotEmpty) {
        await _prefs.setBool(
          GenrePreferencesController.dismissedStorageKey,
          true,
        );
      }
    }

    if (prefs['celebrations'] case final Map<dynamic, dynamic> map) {
      await _prefs.setString(
        CelebrationSettingsController.storageKey,
        jsonEncode(Map<String, dynamic>.from(map)),
      );
    }

    if (prefs['notifications'] case final Map<dynamic, dynamic> map) {
      await _prefs.setString(
        NotificationSettingsController.storageKey,
        jsonEncode(Map<String, dynamic>.from(map)),
      );
    }

    if (prefs['profileCover'] case final Map<dynamic, dynamic> map) {
      await _prefs.setString(
        ProfileCoverController.storageKey,
        jsonEncode(Map<String, dynamic>.from(map)),
      );
    }
  }

  static Map<String, dynamic>? _tryDecodeMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}
