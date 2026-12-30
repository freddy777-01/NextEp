import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/backup/backup_engine.dart';
import 'package:nextep/core/backup/backup_models.dart';
import 'package:nextep/core/backup/nextep_backup_codec.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/backup_state_table.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/theme/theme_mode_provider.dart';
import 'package:nextep/features/discover/data/genre_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('full backup -> wipe -> replace restore round-trip preserves zero data loss',
      () async {
    final now = DateTime.utc(2026, 12, 30, 22, 15);
    SharedPreferences.setMockInitialValues({
      ThemeModeController.storageKey: 'dark',
      GenrePreferencesController.genresStorageKey: ['action', 'scifi'],
    });
    final prefs1 = await SharedPreferences.getInstance();
    final db1 = AppDatabase(NativeDatabase.memory());
    addTearDown(db1.close);

    final tvId = await db1.upsertShowPreservingUserState(
      source: MediaSource.tmdb,
      externalId: 'tv_100',
      mediaType: MediaType.tv,
      title: 'Severance',
      overview: 'Office mystery',
      genreIds: '18,9648,10765',
      initialStatus: ShowStatus.watching,
      initialFavorite: true,
      syncedAt: now,
    );
    await db1.upsertEpisodesPreservingWatchState(tvId, [
      (
        seasonNumber: 1,
        episodeNumber: 1,
        title: 'Good News About Hell',
        airDate: DateTime.utc(2022, 2, 18),
      ),
      (
        seasonNumber: 1,
        episodeNumber: 2,
        title: 'Half Loop',
        airDate: DateTime.utc(2022, 2, 18),
      ),
    ]);
    final eps1 = await db1.getEpisodesForShow(tvId);
    await db1.setEpisodeWatched(eps1.first.localId, watched: true);

    await db1.upsertShowPreservingUserState(
      source: MediaSource.tmdb,
      externalId: 'mov_200',
      mediaType: MediaType.movie,
      title: 'Dune',
      overview: 'Arrakis',
      genreIds: '878,12',
      initialStatus: ShowStatus.completed,
      initialFavorite: true,
      syncedAt: now,
    );

    final engine1 = BackupEngine(
      database: db1,
      preferences: prefs1,
      codec: const NextEpBackupCodec(pbkdf2Iterations: 500),
      now: () => now,
    );

    final exported = await engine1.exportBytes(passphrase: 'nextep-pass');
    expect(exported.payload.tvShowCount, 1);
    expect(exported.payload.movieCount, 1);
    expect(exported.payload.watchedEpisodeCount, 1);

    // Simulate brand-new wiped device with fresh DB and empty SharedPreferences.
    SharedPreferences.setMockInitialValues({});
    final prefs2 = await SharedPreferences.getInstance();
    final db2 = AppDatabase(NativeDatabase.memory());
    addTearDown(db2.close);

    final engine2 = BackupEngine(
      database: db2,
      preferences: prefs2,
      codec: const NextEpBackupCodec(pbkdf2Iterations: 500),
      now: () => now,
    );

    final decoded = await engine2.decodeBytes(
      exported.bytes,
      passphrase: 'nextep-pass',
    );
    await engine2.applyRestore(
      decoded,
      provider: BackupProviderType.localFile,
      mode: BackupRestoreMode.replace,
    );

    final restoredShows = await db2.getAllShows();
    final restoredEps = await db2.getAllEpisodes();
    expect(restoredShows, hasLength(2));
    expect(restoredEps, hasLength(2));

    final severance =
        restoredShows.firstWhere((s) => s.externalId == 'tv_100');
    expect(severance.isFavorite, isTrue);
    expect(severance.genreIds, '18,9648,10765');
    expect(restoredEps.where((e) => e.watched), hasLength(1));

    // Restored preferences & BackupStates timestamp
    expect(prefs2.getString(ThemeModeController.storageKey), 'dark');
    expect(
      prefs2.getStringList(GenrePreferencesController.genresStorageKey),
      ['action', 'scifi'],
    );
    final state = await db2.getBackupState(BackupProviderType.localFile);
    expect(state?.lastRestoreAt, isNotNull);
  });

  test('merge restore preserves existing local titles and merges watched episodes',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    // Existing local show (different from backup) + shared show with E01 watched locally.
    await db.upsertShowPreservingUserState(
      source: MediaSource.tmdb,
      externalId: 'local_only',
      mediaType: MediaType.movie,
      title: 'Local Only Film',
      overview: '',
      initialStatus: ShowStatus.wishlist,
    );
    final sharedId = await db.upsertShowPreservingUserState(
      source: MediaSource.tmdb,
      externalId: 'shared_tv',
      mediaType: MediaType.tv,
      title: 'Shared Show',
      overview: '',
    );
    await db.upsertEpisodesPreservingWatchState(sharedId, [
      (seasonNumber: 1, episodeNumber: 1, title: 'E1', airDate: null),
      (seasonNumber: 1, episodeNumber: 2, title: 'E2', airDate: null),
    ]);
    final localEps = await db.getEpisodesForShow(sharedId);
    await db.setEpisodeWatched(localEps[0].localId, watched: true);

    final backupPayload = NextEpBackupPayload(
      schemaVersion: kBackupSchemaVersion,
      exportedAt: DateTime.utc(2026, 12, 30),
      appVersion: '1.0.0',
      shows: const [
        BackupShowRecord(
          source: MediaSource.tmdb,
          externalId: 'shared_tv',
          mediaType: MediaType.tv,
          title: 'Shared Show',
          status: ShowStatus.watching,
        ),
        BackupShowRecord(
          source: MediaSource.tmdb,
          externalId: 'backup_only',
          mediaType: MediaType.movie,
          title: 'Backup Film',
          status: ShowStatus.completed,
        ),
      ],
      episodes: const [
        BackupEpisodeRecord(
          source: MediaSource.tmdb,
          showExternalId: 'shared_tv',
          seasonNumber: 1,
          episodeNumber: 1,
          title: 'E1',
          watched: false,
        ),
        BackupEpisodeRecord(
          source: MediaSource.tmdb,
          showExternalId: 'shared_tv',
          seasonNumber: 1,
          episodeNumber: 2,
          title: 'E2',
          watched: true,
        ),
      ],
    );

    final engine = BackupEngine(database: db, preferences: prefs);
    await engine.applyRestore(
      backupPayload,
      provider: BackupProviderType.googleDrive,
      mode: BackupRestoreMode.merge,
    );

    final shows = await db.getAllShows();
    expect(shows.map((s) => s.externalId), containsAll(['local_only', 'shared_tv', 'backup_only']));

    final mergedEps = await db.getEpisodesForShow(sharedId);
    // Both E1 (watched locally) and E2 (watched in backup) remain watched!
    expect(mergedEps.every((e) => e.watched), isTrue);
  });
}
