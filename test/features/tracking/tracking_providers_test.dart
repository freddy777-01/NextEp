import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/features/tracking/data/tracking_providers.dart';

void main() {
  final now = DateTime(2026, 12, 30, 12);

  Show makeShow({
    required int id,
    required String title,
    MediaType mediaType = MediaType.tv,
    ShowStatus status = ShowStatus.watching,
    bool isFavorite = false,
    DateTime? releaseDate,
  }) {
    return Show(
      localId: id,
      source: MediaSource.tmdb,
      externalId: '$id',
      mediaType: mediaType,
      title: title,
      overview: '',
      posterPath: null,
      backdropPath: null,
      releaseDate: releaseDate,
      voteAverage: 8.2,
      voteCount: 500,
      isFavorite: isFavorite,
      genreIds: '',
      status: status,
      lastSyncedAt: now,
    );
  }

  Episode makeEpisode({
    required int id,
    required int showId,
    required int season,
    required int episode,
    required String title,
    DateTime? airDate,
    bool watched = false,
  }) {
    return Episode(
      localId: id,
      showLocalId: showId,
      seasonNumber: season,
      episodeNumber: episode,
      title: title,
      airDate: airDate,
      watched: watched,
      watchedAt: watched ? now : null,
    );
  }

  test('computeTvUpNextItems finds next unwatched aired episode & progress',
      () {
    final shows = [
      makeShow(id: 1, title: 'Severance'),
      makeShow(id: 2, title: 'Dune', mediaType: MediaType.movie),
    ];
    final episodes = [
      makeEpisode(
        id: 10,
        showId: 1,
        season: 1,
        episode: 1,
        title: 'Good News About Hell',
        airDate: DateTime(2026, 12, 1),
        watched: true,
      ),
      makeEpisode(
        id: 11,
        showId: 1,
        season: 1,
        episode: 2,
        title: 'Half Loop',
        airDate: DateTime(2026, 12, 8),
        watched: false,
      ),
      makeEpisode(
        id: 12,
        showId: 1,
        season: 1,
        episode: 3,
        title: 'Future Ep',
        airDate: DateTime(2027, 1, 15),
        watched: false,
      ),
    ];

    final items = computeTvUpNextItems(
      shows: shows,
      episodes: episodes,
      now: now,
    );

    expect(items, hasLength(1));
    final sev = items.first;
    expect(sev.nextEpisode?.episodeNumber, 2);
    expect(sev.unwatchedAiredCount, 1);
    expect(sev.watchedCount, 1);
    expect(sev.seasonWatchedCount, 1);
    expect(sev.seasonTotalCount, 3);
    expect(sev.seasonProgress, closeTo(1 / 3, 0.001));
  });

  test('computeCalendarGroups groups upcoming TV and movie releases by day',
      () {
    final shows = [
      makeShow(id: 1, title: 'Severance'),
      makeShow(
        id: 2,
        title: 'Upcoming Film',
        mediaType: MediaType.movie,
        releaseDate: DateTime(2026, 12, 31),
      ),
      makeShow(
        id: 3,
        title: 'Dropped Show',
        status: ShowStatus.dropped,
      ),
    ];
    final episodes = [
      makeEpisode(
        id: 20,
        showId: 1,
        season: 2,
        episode: 1,
        title: 'Hello, Ms. Cobel',
        airDate: DateTime(2026, 12, 31),
      ),
      makeEpisode(
        id: 21,
        showId: 3,
        season: 1,
        episode: 1,
        title: 'Ignored',
        airDate: DateTime(2026, 12, 31),
      ),
    ];

    final groups = computeCalendarGroups(
      shows: shows,
      episodes: episodes,
      now: now,
    );

    expect(groups, hasLength(1));
    expect(formatCalendarDayHeading(groups.first.day, now: now), 'Tomorrow');
    expect(groups.first.entries, hasLength(2));
  });

  test('computeProfileStats aggregates watched episodes, movies, and favorites',
      () {
    final shows = [
      makeShow(id: 1, title: 'Show A', isFavorite: true),
      makeShow(
        id: 2,
        title: 'Movie A',
        mediaType: MediaType.movie,
        status: ShowStatus.completed,
        isFavorite: true,
      ),
      makeShow(
        id: 3,
        title: 'Movie B',
        mediaType: MediaType.movie,
        status: ShowStatus.watching,
      ),
    ];
    final episodes = [
      makeEpisode(id: 1, showId: 1, season: 1, episode: 1, title: 'E1', watched: true),
      makeEpisode(id: 2, showId: 1, season: 1, episode: 2, title: 'E2', watched: false),
    ];

    final stats = computeProfileStats(shows: shows, episodes: episodes);
    expect(stats.totalShows, 1);
    expect(stats.totalMovies, 2);
    expect(stats.episodesWatched, 1);
    expect(stats.moviesWatched, 1);
    expect(stats.favoritesCount, 2);
    expect(stats.statusCounts[ShowStatus.watching], 2);
    expect(stats.statusCounts[ShowStatus.completed], 1);
  });

  test('isMovieUnreleased transitions automatically once release day arrives',
      () {
    final movie = makeShow(
      id: 99,
      title: 'Tomorrow Premiere',
      mediaType: MediaType.movie,
      releaseDate: DateTime(2026, 12, 31),
    );

    // Day before release -> unreleased (lives in UPCOMING).
    expect(isMovieUnreleased(movie, now: DateTime(2026, 12, 30, 16)), isTrue);

    // On release day -> released (automatically moves to WATCH LIST -> To Watch).
    expect(isMovieUnreleased(movie, now: DateTime(2026, 12, 31, 8)), isFalse);

    // After release day -> still released.
    expect(isMovieUnreleased(movie, now: DateTime(2027, 1, 2)), isFalse);
  });
}
