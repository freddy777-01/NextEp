import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/config/app_config.dart';
import 'package:nextep/core/config/app_flavor.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/metadata_repository.dart';
import 'package:nextep/core/metadata/models/media_models.dart';
import 'package:nextep/core/metadata/tmdb/tmdb_api_client.dart';

class _StubTmdbClient extends TmdbApiClient {
  _StubTmdbClient()
      : super(
          config: const AppConfig(
            flavor: AppFlavor.dev,
            tmdbApiKey: 'stub',
            tmdbReadAccessToken: '',
            tvdbApiKey: '',
            dropboxAppKey: '',
          ),
        );

  int feedCalls = 0;
  bool shouldFail = false;

  @override
  Future<List<MediaSummary>> fetchCatalogFeed(
    CatalogFeedType feed, {
    int page = 1,
  }) async {
    feedCalls++;
    if (shouldFail) {
      throw const MetadataException('Offline');
    }
    return const [
      MediaSummary(
        source: MediaSource.tmdb,
        externalId: '550',
        mediaType: MediaType.movie,
        title: 'Fight Club',
        voteAverage: 8.4,
        voteCount: 28000,
      ),
    ];
  }

  @override
  Future<List<EpisodeSummary>> fetchTvSeasonEpisodes({
    required String externalId,
    required int seasonNumber,
  }) async {
    return [
      EpisodeSummary(
        seasonNumber: seasonNumber,
        episodeNumber: 1,
        title: 'Pilot',
        airDate: DateTime.utc(2022, 2, 18),
      ),
      EpisodeSummary(
        seasonNumber: seasonNumber,
        episodeNumber: 2,
        title: 'Half Loop',
        airDate: DateTime.utc(2022, 2, 18),
      ),
    ];
  }
}

void main() {
  late AppDatabase db;
  late _StubTmdbClient stubClient;
  late DateTime currentTime;
  late MetadataRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    stubClient = _StubTmdbClient();
    currentTime = DateTime.utc(2026, 12, 30, 12);
    repo = MetadataRepository(
      database: db,
      tmdbClient: stubClient,
      feedCacheTtl: const Duration(hours: 6),
      now: () => currentTime,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('caches catalog feed within TTL and falls back to stale cache offline',
      () async {
    final first = await repo.getCatalogFeed(CatalogFeedType.trendingMovies);
    expect(first, hasLength(1));
    expect(stubClient.feedCalls, 1);

    // Within 6h TTL -> served from Drift cache without network call.
    currentTime = currentTime.add(const Duration(hours: 2));
    final second = await repo.getCatalogFeed(CatalogFeedType.trendingMovies);
    expect(second.first.title, 'Fight Club');
    expect(stubClient.feedCalls, 1);

    // Past TTL and offline -> attempts refresh, falls back to stale cache.
    currentTime = currentTime.add(const Duration(hours: 8));
    stubClient.shouldFail = true;
    final offline = await repo.getCatalogFeed(CatalogFeedType.trendingMovies);
    expect(offline.first.title, 'Fight Club');
    expect(stubClient.feedCalls, 2);
  });

  test('syncs TV show and episodes into Drift while preserving watched progress',
      () async {
    const detail = MediaDetail(
      summary: MediaSummary(
        source: MediaSource.tmdb,
        externalId: '95396',
        mediaType: MediaType.tv,
        title: 'Severance',
        overview: 'Workplace sci-fi thriller.',
        voteAverage: 8.4,
        voteCount: 2000,
      ),
      seasons: [
        SeasonSummary(seasonNumber: 0, name: 'Specials', episodeCount: 1),
        SeasonSummary(seasonNumber: 1, name: 'Season 1', episodeCount: 2),
      ],
    );

    final showLocalId = await repo.addOrSyncToLibrary(detail);
    await repo.setFavorite(showLocalId, isFavorite: true);
    await repo.updateStatus(showLocalId, ShowStatus.onHold);

    final eps = await db.watchEpisodesForShow(showLocalId).first;
    expect(eps, hasLength(2));
    await repo.setEpisodeWatched(eps.first.localId, watched: true);

    // Re-syncing updated metadata preserves favorite, status, and watched flag.
    await repo.addOrSyncToLibrary(detail);

    final refreshedShow =
        await db.findShowByExternalKey(MediaSource.tmdb, '95396');
    expect(refreshedShow?.isFavorite, isTrue);
    expect(refreshedShow?.status, ShowStatus.onHold);

    final refreshedEps = await db.watchEpisodesForShow(showLocalId).first;
    expect(refreshedEps.first.watched, isTrue);
    expect(refreshedEps.last.watched, isFalse);
  });
}
