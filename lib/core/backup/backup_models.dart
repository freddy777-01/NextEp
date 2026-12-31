import '../database/tables/backup_state_table.dart';
import '../database/tables/shows_table.dart';

/// Current schema version of the JSON payload stored inside `.nextep` files.
const int kBackupSchemaVersion = 1;

/// Default filename used across Local, Google Drive, and Dropbox backups.
const String kNextEpBackupFileName = 'nextep_backup.nextep';

/// File extension for NextEp backup containers.
const String kNextEpBackupExtension = 'nextep';

enum BackupRestoreMode {
  replace('Replace local data'),
  merge('Merge with local data');

  const BackupRestoreMode(this.label);
  final String label;
}

/// Typed exception raised during backup encoding, encryption, cloud sync, or restore.
class BackupException implements Exception {
  const BackupException(
    this.message, {
    this.isInvalidPassphrase = false,
    this.isCancelled = false,
    this.isAuthRequired = false,
  });

  final String message;
  final bool isInvalidPassphrase;
  final bool isCancelled;
  final bool isAuthRequired;

  @override
  String toString() => 'BackupException($message)';
}

/// Lightweight metadata describing an existing remote or local backup file.
class BackupFileMetadata {
  const BackupFileMetadata({
    required this.provider,
    required this.fileName,
    this.remoteFileId,
    this.modifiedAt,
    this.sizeBytes,
  });

  final BackupProviderType provider;
  final String fileName;
  final String? remoteFileId;
  final DateTime? modifiedAt;
  final int? sizeBytes;
}

/// Header inspection result for a `.nextep` binary container.
class NextEpContainerHeader {
  const NextEpContainerHeader({
    required this.formatVersion,
    required this.isEncrypted,
  });

  final int formatVersion;
  final bool isEncrypted;
}

/// Serialized show/movie entry keyed by `source + externalId` (independent of local SQLite IDs).
class BackupShowRecord {
  const BackupShowRecord({
    required this.source,
    required this.externalId,
    required this.mediaType,
    required this.title,
    this.overview = '',
    this.posterPath,
    this.backdropPath,
    this.releaseDate,
    this.voteAverage,
    this.voteCount = 0,
    this.isFavorite = false,
    this.genreIds = '',
    this.productionStatus,
    this.status = ShowStatus.wishlist,
    this.lastSyncedAt,
  });

  final MediaSource source;
  final String externalId;
  final MediaType mediaType;
  final String title;
  final String overview;
  final String? posterPath;
  final String? backdropPath;
  final DateTime? releaseDate;
  final double? voteAverage;
  final int voteCount;
  final bool isFavorite;
  final String genreIds;
  final String? productionStatus;
  final ShowStatus status;
  final DateTime? lastSyncedAt;

  Map<String, dynamic> toJson() => {
        'source': source.storageKey,
        'externalId': externalId,
        'mediaType': mediaType.storageKey,
        'title': title,
        'overview': overview,
        'posterPath': posterPath,
        'backdropPath': backdropPath,
        'releaseDate': releaseDate?.toUtc().toIso8601String(),
        'voteAverage': voteAverage,
        'voteCount': voteCount,
        'isFavorite': isFavorite,
        'genreIds': genreIds,
        'productionStatus': productionStatus,
        'status': status.storageKey,
        'lastSyncedAt': lastSyncedAt?.toUtc().toIso8601String(),
      };

  factory BackupShowRecord.fromJson(Map<String, dynamic> json) {
    return BackupShowRecord(
      source: MediaSource.fromStorageKey(json['source'] as String? ?? 'tmdb'),
      externalId: json['externalId']?.toString() ?? '',
      mediaType: MediaType.fromStorageKey(json['mediaType'] as String? ?? 'tv'),
      title: json['title'] as String? ?? 'Untitled',
      overview: json['overview'] as String? ?? '',
      posterPath: json['posterPath'] as String?,
      backdropPath: json['backdropPath'] as String?,
      releaseDate: _parseDate(json['releaseDate'] as String?),
      voteAverage: (json['voteAverage'] as num?)?.toDouble(),
      voteCount: (json['voteCount'] as num?)?.toInt() ?? 0,
      isFavorite: json['isFavorite'] as bool? ?? false,
      genreIds: json['genreIds'] as String? ?? '',
      productionStatus: json['productionStatus'] as String?,
      status: ShowStatus.fromStorageKey(json['status'] as String? ?? 'wishlist'),
      lastSyncedAt: _parseDate(json['lastSyncedAt'] as String?),
    );
  }
}

/// Serialized episode entry linked to its parent show by `source + showExternalId`.
class BackupEpisodeRecord {
  const BackupEpisodeRecord({
    required this.source,
    required this.showExternalId,
    required this.seasonNumber,
    required this.episodeNumber,
    this.title = '',
    this.airDate,
    this.watched = false,
    this.watchedAt,
  });

  final MediaSource source;
  final String showExternalId;
  final int seasonNumber;
  final int episodeNumber;
  final String title;
  final DateTime? airDate;
  final bool watched;
  final DateTime? watchedAt;

  Map<String, dynamic> toJson() => {
        'source': source.storageKey,
        'showExternalId': showExternalId,
        'seasonNumber': seasonNumber,
        'episodeNumber': episodeNumber,
        'title': title,
        'airDate': airDate?.toUtc().toIso8601String(),
        'watched': watched,
        'watchedAt': watchedAt?.toUtc().toIso8601String(),
      };

  factory BackupEpisodeRecord.fromJson(Map<String, dynamic> json) {
    return BackupEpisodeRecord(
      source: MediaSource.fromStorageKey(json['source'] as String? ?? 'tmdb'),
      showExternalId: json['showExternalId']?.toString() ?? '',
      seasonNumber: (json['seasonNumber'] as num?)?.toInt() ?? 0,
      episodeNumber: (json['episodeNumber'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      airDate: _parseDate(json['airDate'] as String?),
      watched: json['watched'] as bool? ?? false,
      watchedAt: _parseDate(json['watchedAt'] as String?),
    );
  }
}

/// Complete portable NextEp backup snapshot stored inside `.nextep` files.
class NextEpBackupPayload {
  const NextEpBackupPayload({
    required this.schemaVersion,
    required this.exportedAt,
    required this.appVersion,
    required this.shows,
    required this.episodes,
    this.preferences = const {},
  });

  final int schemaVersion;
  final DateTime exportedAt;
  final String appVersion;
  final List<BackupShowRecord> shows;
  final List<BackupEpisodeRecord> episodes;
  final Map<String, dynamic> preferences;

  int get tvShowCount =>
      shows.where((s) => s.mediaType == MediaType.tv).length;

  int get movieCount =>
      shows.where((s) => s.mediaType == MediaType.movie).length;

  int get watchedEpisodeCount => episodes.where((e) => e.watched).length;

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'exportedAt': exportedAt.toUtc().toIso8601String(),
        'appVersion': appVersion,
        'shows': shows.map((s) => s.toJson()).toList(),
        'episodes': episodes.map((e) => e.toJson()).toList(),
        'preferences': preferences,
      };

  factory NextEpBackupPayload.fromJson(Map<String, dynamic> json) {
    final schemaVersion = (json['schemaVersion'] as num?)?.toInt();
    if (schemaVersion == null || schemaVersion < 1) {
      throw const BackupException('Backup file is missing a valid schema version.');
    }
    if (schemaVersion > kBackupSchemaVersion) {
      throw BackupException(
        'Backup schema v$schemaVersion requires a newer version of NextEp.',
      );
    }

    final rawShows = (json['shows'] as List<dynamic>? ?? const []);
    final rawEpisodes = (json['episodes'] as List<dynamic>? ?? const []);
    final rawPrefs = json['preferences'];

    return NextEpBackupPayload(
      schemaVersion: schemaVersion,
      exportedAt:
          _parseDate(json['exportedAt'] as String?) ?? DateTime.now().toUtc(),
      appVersion: json['appVersion'] as String? ?? '1.0.0',
      shows: rawShows
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => BackupShowRecord.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      episodes: rawEpisodes
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (m) => BackupEpisodeRecord.fromJson(Map<String, dynamic>.from(m)),
          )
          .toList(),
      preferences: rawPrefs is Map
          ? Map<String, dynamic>.from(rawPrefs)
          : const {},
    );
  }
}

DateTime? _parseDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  return DateTime.tryParse(raw.trim());
}
