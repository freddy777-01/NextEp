import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables/backup_state_table.dart';
import 'tables/catalog_cache_table.dart';
import 'tables/episodes_table.dart';
import 'tables/shows_table.dart';

part 'app_database.g.dart';

/// Primary local-first SQLite database for NextEp.
@DriftDatabase(tables: [Shows, Episodes, BackupStates, CatalogCacheEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(shows, shows.backdropPath);
            await m.addColumn(shows, shows.releaseDate);
            await m.addColumn(shows, shows.voteAverage);
            await m.addColumn(shows, shows.voteCount);
            await m.addColumn(shows, shows.isFavorite);
            await m.createTable(catalogCacheEntries);
          }
          if (from < 3) {
            await m.addColumn(shows, shows.genreIds);
          }
          if (from < 4) {
            await m.addColumn(shows, shows.productionStatus);
          }
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'nextep_db');
  }

  /// Watches all tracked shows and movies ordered by most recently synced.
  Stream<List<Show>> watchLibraryShows() {
    return (select(shows)
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.lastSyncedAt,
                  mode: OrderingMode.desc,
                ),
            (t) => OrderingTerm(expression: t.title),
          ]))
        .watch();
  }

  /// Finds a tracked show/movie by its provider source and external ID.
  Future<Show?> findShowByExternalKey(
    MediaSource source,
    String externalId,
  ) {
    return (select(shows)
          ..where(
            (t) =>
                t.source.equalsValue(source) & t.externalId.equals(externalId),
          ))
        .getSingleOrNull();
  }

  /// Watches a single tracked show/movie by provider source and external ID.
  Stream<Show?> watchShowByExternalKey(
    MediaSource source,
    String externalId,
  ) {
    return (select(shows)
          ..where(
            (t) =>
                t.source.equalsValue(source) & t.externalId.equals(externalId),
          ))
        .watchSingleOrNull();
  }

  /// Watches all cached episodes across every tracked show.
  Stream<List<Episode>> watchAllEpisodes() {
    return (select(episodes)
          ..orderBy([
            (t) => OrderingTerm(expression: t.seasonNumber),
            (t) => OrderingTerm(expression: t.episodeNumber),
          ]))
        .watch();
  }

  /// Watches all cached episodes for a tracked show ordered by season/episode.
  Stream<List<Episode>> watchEpisodesForShow(int showLocalId) {
    return (select(episodes)
          ..where((t) => t.showLocalId.equals(showLocalId))
          ..orderBy([
            (t) => OrderingTerm(expression: t.seasonNumber),
            (t) => OrderingTerm(expression: t.episodeNumber),
          ]))
        .watch();
  }

  /// Inserts a show or updates its metadata without clobbering user status/favorite.
  Future<int> upsertShowPreservingUserState({
    required MediaSource source,
    required String externalId,
    required MediaType mediaType,
    required String title,
    required String overview,
    String? posterPath,
    String? backdropPath,
    DateTime? releaseDate,
    double? voteAverage,
    int voteCount = 0,
    String genreIds = '',
    String? productionStatus,
    ShowStatus initialStatus = ShowStatus.watching,
    bool initialFavorite = false,
    DateTime? syncedAt,
  }) async {
    final now = syncedAt ?? DateTime.now().toUtc();
    return transaction(() async {
      final existing = await findShowByExternalKey(source, externalId);
      if (existing == null) {
        return into(shows).insert(
          ShowsCompanion.insert(
            source: source,
            externalId: externalId,
            mediaType: Value(mediaType),
            title: title,
            overview: Value(overview),
            posterPath: Value(posterPath),
            backdropPath: Value(backdropPath),
            releaseDate: Value(releaseDate),
            voteAverage: Value(voteAverage),
            voteCount: Value(voteCount),
            isFavorite: Value(initialFavorite),
            genreIds: Value(genreIds),
            productionStatus: Value(productionStatus),
            status: Value(initialStatus),
            lastSyncedAt: Value(now),
          ),
        );
      }

      await (update(shows)..where((t) => t.localId.equals(existing.localId)))
          .write(
        ShowsCompanion(
          mediaType: Value(mediaType),
          title: Value(title),
          overview: Value(overview),
          posterPath: Value(posterPath),
          backdropPath: Value(backdropPath),
          releaseDate: Value(releaseDate),
          voteAverage: Value(voteAverage),
          voteCount: Value(voteCount),
          genreIds: genreIds.isNotEmpty
              ? Value(genreIds)
              : const Value.absent(),
          productionStatus:
              (productionStatus != null && productionStatus.trim().isNotEmpty)
                  ? Value(productionStatus.trim())
                  : const Value.absent(),
          lastSyncedAt: Value(now),
        ),
      );
      return existing.localId;
    });
  }

  /// Upserts episodes for a show while preserving each episode's watched state.
  Future<void> upsertEpisodesPreservingWatchState(
    int showLocalId,
    List<({int seasonNumber, int episodeNumber, String title, DateTime? airDate})>
        incoming,
  ) async {
    if (incoming.isEmpty) return;

    await transaction(() async {
      final existingRows = await (select(episodes)
            ..where((t) => t.showLocalId.equals(showLocalId)))
          .get();

      final existingByKey = <(int, int), Episode>{
        for (final ep in existingRows) (ep.seasonNumber, ep.episodeNumber): ep,
      };

      for (final item in incoming) {
        final match = existingByKey[(item.seasonNumber, item.episodeNumber)];
        if (match == null) {
          await into(episodes).insert(
            EpisodesCompanion.insert(
              showLocalId: showLocalId,
              seasonNumber: item.seasonNumber,
              episodeNumber: item.episodeNumber,
              title: Value(item.title),
              airDate: Value(item.airDate),
            ),
          );
        } else {
          await (update(episodes)
                ..where((t) => t.localId.equals(match.localId)))
              .write(
            EpisodesCompanion(
              title: Value(item.title),
              airDate: Value(item.airDate),
            ),
          );
        }
      }
    });
  }

  Future<void> updateShowStatus(int localId, ShowStatus status) {
    return (update(shows)..where((t) => t.localId.equals(localId)))
        .write(ShowsCompanion(status: Value(status)));
  }

  Future<void> setShowFavorite(int localId, {required bool isFavorite}) {
    return (update(shows)..where((t) => t.localId.equals(localId)))
        .write(ShowsCompanion(isFavorite: Value(isFavorite)));
  }

  Future<void> setEpisodeWatched(
    int episodeLocalId, {
    required bool watched,
    DateTime? watchedAt,
  }) {
    return (update(episodes)..where((t) => t.localId.equals(episodeLocalId)))
        .write(
      EpisodesCompanion(
        watched: Value(watched),
        watchedAt: Value(watched ? (watchedAt ?? DateTime.now().toUtc()) : null),
      ),
    );
  }

  /// Marks episodes in a given season watched or unwatched in one update.
  /// When [airedOnly] is true and [watched] is true, future unaired episodes are untouched.
  Future<void> setSeasonEpisodesWatched({
    required int showLocalId,
    required int seasonNumber,
    required bool watched,
    bool airedOnly = false,
    DateTime? watchedAt,
    DateTime? now,
  }) async {
    if (!watched || !airedOnly) {
      await (update(episodes)
            ..where(
              (t) =>
                  t.showLocalId.equals(showLocalId) &
                  t.seasonNumber.equals(seasonNumber),
            ))
          .write(
        EpisodesCompanion(
          watched: Value(watched),
          watchedAt:
              Value(watched ? (watchedAt ?? DateTime.now().toUtc()) : null),
        ),
      );
      return;
    }

    final cutoff = now ?? DateTime.now();
    final todayEnd = DateTime(cutoff.year, cutoff.month, cutoff.day, 23, 59, 59);
    final stamp = watchedAt ?? cutoff.toUtc();
    final rows = await (select(episodes)
          ..where(
            (t) =>
                t.showLocalId.equals(showLocalId) &
                t.seasonNumber.equals(seasonNumber),
          ))
        .get();

    await transaction(() async {
      for (final ep in rows) {
        final air = ep.airDate?.toLocal();
        final isAired = air == null || !air.isAfter(todayEnd);
        if (isAired && !ep.watched) {
          await (update(episodes)..where((t) => t.localId.equals(ep.localId)))
              .write(
            EpisodesCompanion(
              watched: const Value(true),
              watchedAt: Value(stamp),
            ),
          );
        }
      }
    });
  }

  /// Marks all regular aired episodes (season > 0) for a show watched.
  Future<void> setAllAiredEpisodesWatched({
    required int showLocalId,
    DateTime? now,
  }) async {
    final cutoff = now ?? DateTime.now();
    final todayEnd = DateTime(cutoff.year, cutoff.month, cutoff.day, 23, 59, 59);
    final watchedAt = cutoff.toUtc();
    final rows = await (select(episodes)
          ..where(
            (t) =>
                t.showLocalId.equals(showLocalId) &
                t.seasonNumber.isBiggerThanValue(0),
          ))
        .get();

    await transaction(() async {
      for (final ep in rows) {
        final air = ep.airDate?.toLocal();
        final isAired = air == null || !air.isAfter(todayEnd);
        if (isAired && !ep.watched) {
          await (update(episodes)..where((t) => t.localId.equals(ep.localId)))
              .write(
            EpisodesCompanion(
              watched: const Value(true),
              watchedAt: Value(watchedAt),
            ),
          );
        }
      }
    });
  }

  /// Returns all cached episodes for a show once.
  Future<List<Episode>> getEpisodesForShow(int showLocalId) {
    return (select(episodes)
          ..where((t) => t.showLocalId.equals(showLocalId))
          ..orderBy([
            (t) => OrderingTerm(expression: t.seasonNumber),
            (t) => OrderingTerm(expression: t.episodeNumber),
          ]))
        .get();
  }

  /// Restores an exact snapshot of episode watched states (used for season Undo).
  Future<void> restoreEpisodesWatchState(
    List<({int localId, bool watched, DateTime? watchedAt})> snapshot,
  ) async {
    await transaction(() async {
      for (final item in snapshot) {
        await (update(episodes)..where((t) => t.localId.equals(item.localId)))
            .write(
          EpisodesCompanion(
            watched: Value(item.watched),
            watchedAt: Value(item.watchedAt),
          ),
        );
      }
    });
  }

  Future<void> deleteShowById(int localId) {
    return (delete(shows)..where((t) => t.localId.equals(localId))).go();
  }

  Future<CatalogCacheEntry?> getCatalogCache(String cacheKey) {
    return (select(catalogCacheEntries)
          ..where((t) => t.cacheKey.equals(cacheKey)))
        .getSingleOrNull();
  }

  Future<void> putCatalogCache({
    required String cacheKey,
    required String payloadJson,
    required DateTime cachedAt,
    required DateTime expiresAt,
  }) {
    return into(catalogCacheEntries).insertOnConflictUpdate(
      CatalogCacheEntriesCompanion.insert(
        cacheKey: cacheKey,
        payloadJson: payloadJson,
        cachedAt: cachedAt,
        expiresAt: expiresAt,
      ),
    );
  }

  /// Returns all tracked shows once for backup export.
  Future<List<Show>> getAllShows() => select(shows).get();

  /// Returns all cached episodes once for backup export.
  Future<List<Episode>> getAllEpisodes() => select(episodes).get();

  /// Watches per-provider backup timestamps and remote file IDs.
  Stream<List<BackupStateEntry>> watchBackupStates() =>
      select(backupStates).watch();

  /// Fetches saved backup metadata for a single provider.
  Future<BackupStateEntry?> getBackupState(BackupProviderType provider) {
    return (select(backupStates)
          ..where((t) => t.provider.equalsValue(provider)))
        .getSingleOrNull();
  }

  /// Upserts backup/restore timestamps and optional remote file ID for [provider].
  Future<void> upsertBackupState({
    required BackupProviderType provider,
    DateTime? lastBackupAt,
    DateTime? lastRestoreAt,
    String? remoteFileId,
  }) async {
    final existing = await getBackupState(provider);
    await into(backupStates).insertOnConflictUpdate(
      BackupStatesCompanion.insert(
        provider: provider,
        lastBackupAt: Value(lastBackupAt ?? existing?.lastBackupAt),
        lastRestoreAt: Value(lastRestoreAt ?? existing?.lastRestoreAt),
        remoteFileId: Value(remoteFileId ?? existing?.remoteFileId),
      ),
    );
  }

  /// Atomically replaces or merges tracked shows and episodes from a backup.
  Future<void> restoreLibrarySnapshot({
    required List<ShowsCompanion> incomingShows,
    required Map<String, List<({int seasonNumber, int episodeNumber, String title, DateTime? airDate, bool watched, DateTime? watchedAt})>>
        episodesByShowKey,
    required bool replaceExisting,
  }) async {
    await transaction(() async {
      if (replaceExisting) {
        await delete(episodes).go();
        await delete(shows).go();
      }

      for (final showComp in incomingShows) {
        final source = showComp.source.value;
        final externalId = showComp.externalId.value;
        final existing = await findShowByExternalKey(source, externalId);

        late final int showLocalId;
        if (existing == null) {
          showLocalId = await into(shows).insert(showComp);
        } else {
          showLocalId = existing.localId;
          await (update(shows)..where((t) => t.localId.equals(showLocalId)))
              .write(
            ShowsCompanion(
              title: showComp.title,
              overview: showComp.overview,
              posterPath: showComp.posterPath,
              backdropPath: showComp.backdropPath,
              releaseDate: showComp.releaseDate,
              voteAverage: showComp.voteAverage,
              voteCount: showComp.voteCount,
              isFavorite: Value(existing.isFavorite || showComp.isFavorite.value),
              genreIds: showComp.genreIds.value.isNotEmpty
                  ? showComp.genreIds
                  : const Value.absent(),
              productionStatus: showComp.productionStatus.present &&
                      (showComp.productionStatus.value?.isNotEmpty ?? false)
                  ? showComp.productionStatus
                  : const Value.absent(),
              status: existing.status == ShowStatus.completed
                  ? const Value(ShowStatus.completed)
                  : showComp.status,
              lastSyncedAt: showComp.lastSyncedAt,
            ),
          );
        }

        final showKey = '${source.storageKey}:$externalId';
        final epList = episodesByShowKey[showKey] ?? const [];
        if (epList.isEmpty) continue;

        final existingEps = await getEpisodesForShow(showLocalId);
        final byNum = <(int, int), Episode>{
          for (final ep in existingEps) (ep.seasonNumber, ep.episodeNumber): ep,
        };

        for (final ep in epList) {
          final match = byNum[(ep.seasonNumber, ep.episodeNumber)];
          if (match == null) {
            await into(episodes).insert(
              EpisodesCompanion.insert(
                showLocalId: showLocalId,
                seasonNumber: ep.seasonNumber,
                episodeNumber: ep.episodeNumber,
                title: Value(ep.title),
                airDate: Value(ep.airDate),
                watched: Value(ep.watched),
                watchedAt: Value(ep.watchedAt),
              ),
            );
          } else {
            final mergedWatched =
                replaceExisting ? ep.watched : (match.watched || ep.watched);
            await (update(episodes)..where((t) => t.localId.equals(match.localId)))
                .write(
              EpisodesCompanion(
                title: Value(ep.title),
                airDate: Value(ep.airDate),
                watched: Value(mergedWatched),
                watchedAt: Value(
                  mergedWatched ? (match.watchedAt ?? ep.watchedAt) : null,
                ),
              ),
            );
          }
        }
      }
    });
  }
}
