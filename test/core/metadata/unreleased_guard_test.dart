import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/models/media_models.dart';

void main() {
  final now = DateTime(2026, 12, 30, 15);

  group('isMediaDetailUnreleased & isAirDateUnreleased', () {
    test('treats future release dates and pre-release statuses as unreleased',
        () {
      final secretWars = MediaDetail(
        summary: MediaSummary(
          source: MediaSource.tmdb,
          externalId: '100',
          mediaType: MediaType.movie,
          title: 'Avengers: Secret Wars',
          releaseDate: DateTime(2027, 12, 15),
        ),
        statusText: 'In Production',
      );
      expect(isMediaDetailUnreleased(secretWars, now: now), isTrue);

      // Even without a release date, "In Production" / "Planned" is unreleased.
      const tbaMovie = MediaDetail(
        summary: MediaSummary(
          source: MediaSource.tmdb,
          externalId: '101',
          mediaType: MediaType.movie,
          title: 'Untitled Sci-Fi',
        ),
        statusText: 'Planned',
      );
      expect(isMediaDetailUnreleased(tbaMovie, now: now), isTrue);

      // Future TV series premiere is also unreleased.
      final futureSeries = MediaDetail(
        summary: MediaSummary(
          source: MediaSource.tmdb,
          externalId: '200',
          mediaType: MediaType.tv,
          title: 'Future Show',
          releaseDate: DateTime(2027, 3, 10),
        ),
        statusText: 'Returning Series',
      );
      expect(isMediaDetailUnreleased(futureSeries, now: now), isTrue);

      // Released movie or aired series can be marked watched.
      final released = MediaDetail(
        summary: MediaSummary(
          source: MediaSource.tmdb,
          externalId: '300',
          mediaType: MediaType.movie,
          title: 'Spider-Verse',
          releaseDate: DateTime(2023, 6, 2),
        ),
        statusText: 'Released',
      );
      expect(isMediaDetailUnreleased(released, now: now), isFalse);
    });

    test('setSeasonEpisodesWatched(airedOnly: true) leaves future episodes unwatched',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final showId = await db.upsertShowPreservingUserState(
        source: MediaSource.tmdb,
        externalId: '500',
        mediaType: MediaType.tv,
        title: 'Ongoing Series',
        overview: '',
      );

      await db.upsertEpisodesPreservingWatchState(showId, [
        (
          seasonNumber: 1,
          episodeNumber: 1,
          title: 'Aired Ep',
          airDate: DateTime(2026, 12, 20),
        ),
        (
          seasonNumber: 1,
          episodeNumber: 2,
          title: 'Future Ep',
          airDate: DateTime(2027, 1, 15),
        ),
      ]);

      await db.setSeasonEpisodesWatched(
        showLocalId: showId,
        seasonNumber: 1,
        watched: true,
        airedOnly: true,
        now: now,
      );

      final eps = await db.getEpisodesForShow(showId);
      expect(eps[0].watched, isTrue);
      expect(eps[1].watched, isFalse);
    });
  });
}
