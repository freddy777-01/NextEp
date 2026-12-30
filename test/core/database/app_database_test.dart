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
}
