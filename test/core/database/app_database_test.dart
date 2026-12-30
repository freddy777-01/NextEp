import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/backup_state_table.dart';
import 'package:nextep/core/database/tables/shows_table.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('inserts show, links episodes, and cascades delete', () async {
    final showId = await db.into(db.shows).insert(
          ShowsCompanion.insert(
            source: MediaSource.tmdb,
            externalId: '1396',
            title: 'Breaking Bad',
            status: const Value(ShowStatus.watching),
          ),
        );

    await db.into(db.episodes).insert(
          EpisodesCompanion.insert(
            showLocalId: showId,
            seasonNumber: 1,
            episodeNumber: 1,
            title: const Value('Pilot'),
            watched: const Value(true),
          ),
        );

    final episodesBefore = await db.select(db.episodes).get();
    expect(episodesBefore, hasLength(1));
    expect(episodesBefore.first.watched, isTrue);

    await (db.delete(db.shows)..where((t) => t.localId.equals(showId))).go();

    final episodesAfter = await db.select(db.episodes).get();
    expect(episodesAfter, isEmpty);
  });

  test('stores and updates backup_state per provider', () async {
    final now = DateTime.utc(2026, 12, 30, 9);
    await db.into(db.backupStates).insertOnConflictUpdate(
          BackupStatesCompanion.insert(
            provider: BackupProviderType.googleDrive,
            lastBackupAt: Value(now),
            remoteFileId: const Value('drive-file-123'),
          ),
        );

    final rows = await db.select(db.backupStates).get();
    expect(rows, hasLength(1));
    expect(rows.first.provider, BackupProviderType.googleDrive);
    expect(rows.first.remoteFileId, 'drive-file-123');
  });

  test('marks whole season watched and restores exact prior snapshot on undo',
      () async {
    final showId = await db.into(db.shows).insert(
          ShowsCompanion.insert(
            source: MediaSource.tmdb,
            externalId: '2001',
            title: 'Mayfair Witches',
          ),
        );

    final e1 = await db.into(db.episodes).insert(
          EpisodesCompanion.insert(
            showLocalId: showId,
            seasonNumber: 2,
            episodeNumber: 1,
            watched: const Value(true),
          ),
        );
    final e2 = await db.into(db.episodes).insert(
          EpisodesCompanion.insert(
            showLocalId: showId,
            seasonNumber: 2,
            episodeNumber: 2,
            watched: const Value(false),
          ),
        );

    final before = await db.watchEpisodesForShow(showId).first;
    final snapshot = before
        .map(
          (e) => (
            localId: e.localId,
            watched: e.watched,
            watchedAt: e.watchedAt,
          ),
        )
        .toList();

    await db.setSeasonEpisodesWatched(
      showLocalId: showId,
      seasonNumber: 2,
      watched: true,
    );
    final afterMark = await db.watchEpisodesForShow(showId).first;
    expect(afterMark.every((e) => e.watched), isTrue);

    await db.restoreEpisodesWatchState(snapshot);
    final afterUndo = await db.watchEpisodesForShow(showId).first;
    expect(afterUndo.firstWhere((e) => e.localId == e1).watched, isTrue);
    expect(afterUndo.firstWhere((e) => e.localId == e2).watched, isFalse);
  });
}
