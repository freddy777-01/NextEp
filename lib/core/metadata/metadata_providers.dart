import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../database/app_database.dart';
import '../database/database_providers.dart';
import '../database/tables/shows_table.dart';
import 'metadata_repository.dart';
import 'models/media_models.dart';
import 'tmdb/tmdb_api_client.dart';

typedef MediaDetailKey = ({MediaType mediaType, String externalId});
typedef SeasonEpisodesKey = ({String externalId, int seasonNumber});
typedef ExternalShowKey = ({MediaSource source, String externalId});

final tmdbApiClientProvider = Provider<TmdbApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  return TmdbApiClient(config: config);
});

final metadataRepositoryProvider = Provider<MetadataRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final tmdb = ref.watch(tmdbApiClientProvider);
  return MetadataRepository(database: db, tmdbClient: tmdb);
});

final catalogFeedProvider =
    FutureProvider.family<List<MediaSummary>, CatalogFeedType>((ref, feed) {
  final repo = ref.watch(metadataRepositoryProvider);
  return repo.getCatalogFeed(feed);
});

final upcomingMoviesByWindowProvider =
    FutureProvider.family<List<MediaSummary>, UpcomingWindow>((ref, window) {
  final repo = ref.watch(metadataRepositoryProvider);
  return repo.getUpcomingMovies(window);
});

typedef PersonalizedFeedKey = ({MediaType mediaType, String genreIdsKey});

final personalizedFeedProvider =
    FutureProvider.family<List<MediaSummary>, PersonalizedFeedKey>((ref, key) {
  final repo = ref.watch(metadataRepositoryProvider);
  final ids = key.genreIdsKey
      .split(',')
      .map((s) => int.tryParse(s.trim()))
      .whereType<int>()
      .toList();
  return repo.getPersonalizedFeed(
    mediaType: key.mediaType,
    genreIds: ids,
  );
});

final mediaDetailProvider =
    FutureProvider.autoDispose.family<MediaDetail, MediaDetailKey>((ref, key) {
  final repo = ref.watch(metadataRepositoryProvider);
  return repo.getDetail(
    mediaType: key.mediaType,
    externalId: key.externalId,
  );
});

final seasonEpisodesProvider = FutureProvider.autoDispose
    .family<List<EpisodeSummary>, SeasonEpisodesKey>((ref, key) {
  final repo = ref.watch(metadataRepositoryProvider);
  return repo.getTvSeasonEpisodes(
    externalId: key.externalId,
    seasonNumber: key.seasonNumber,
  );
});

final libraryShowsProvider = StreamProvider<List<Show>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchLibraryShows();
});

final trackedShowProvider =
    StreamProvider.family<Show?, ExternalShowKey>((ref, key) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchShowByExternalKey(key.source, key.externalId);
});

final trackedEpisodesProvider =
    StreamProvider.family<List<Episode>, int>((ref, showLocalId) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchEpisodesForShow(showLocalId);
});
