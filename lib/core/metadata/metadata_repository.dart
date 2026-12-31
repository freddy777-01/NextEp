import 'dart:convert';

import '../database/app_database.dart';
import '../database/tables/shows_table.dart';
import 'models/discover_filter.dart';
import 'models/media_genres.dart';
import 'models/media_models.dart';
import 'tmdb/tmdb_api_client.dart';

typedef ClockCallback = DateTime Function();

/// Coordinates metadata fetching, local TTL caching, offline fallback,
/// and normalization into NextEp's local-first Drift database.
class MetadataRepository {
  MetadataRepository({
    required AppDatabase database,
    required TmdbApiClient tmdbClient,
    this.feedCacheTtl = const Duration(hours: 6),
    this.detailCacheTtl = const Duration(hours: 12),
    ClockCallback? now,
  })  : _db = database,
        _tmdb = tmdbClient,
        _now = now ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final TmdbApiClient _tmdb;
  final Duration feedCacheTtl;
  final Duration detailCacheTtl;
  final ClockCallback _now;

  final Map<String, List<MediaSummary>> _searchCache = {};

  bool get hasTmdbCredentials => _tmdb.hasCredentials;

  Future<List<MediaSummary>> getCatalogFeed(
    CatalogFeedType feed, {
    int page = 1,
    bool forceRefresh = false,
  }) async {
    if (page > 1) {
      return _tmdb.fetchCatalogFeed(feed, page: page);
    }

    final now = _now();
    final cached = await _db.getCatalogCache(feed.cacheKey);

    if (!forceRefresh && cached != null && cached.expiresAt.isAfter(now)) {
      return _decodeSummaryList(cached.payloadJson);
    }

    try {
      final fresh = await _tmdb.fetchCatalogFeed(feed, page: 1);
      await _db.putCatalogCache(
        cacheKey: feed.cacheKey,
        payloadJson: jsonEncode(fresh.map((e) => e.toJson()).toList()),
        cachedAt: now,
        expiresAt: now.add(feedCacheTtl),
      );
      return fresh;
    } on MetadataException {
      if (cached != null) {
        return _decodeSummaryList(cached.payloadJson);
      }
      rethrow;
    }
  }

  /// Fetches upcoming movies filtered to a specific [UpcomingWindow] with Drift TTL caching.
  Future<List<MediaSummary>> getUpcomingMovies(
    UpcomingWindow window, {
    int page = 1,
    bool forceRefresh = false,
  }) async {
    if (window == UpcomingWindow.all) {
      return getCatalogFeed(
        CatalogFeedType.upcomingMovies,
        page: page,
        forceRefresh: forceRefresh,
      );
    }

    if (page > 1) {
      return _tmdb.fetchUpcomingMoviesByWindow(
        window,
        page: page,
        now: _now(),
      );
    }

    final now = _now();
    final cacheKey =
        '${CatalogFeedType.upcomingMovies.cacheKey}:${window.storageKey}';
    final cached = await _db.getCatalogCache(cacheKey);
    if (!forceRefresh && cached != null && cached.expiresAt.isAfter(now)) {
      return _decodeSummaryList(cached.payloadJson);
    }

    try {
      final fresh = await _tmdb.fetchUpcomingMoviesByWindow(
        window,
        page: 1,
        now: now,
      );
      await _db.putCatalogCache(
        cacheKey: cacheKey,
        payloadJson: jsonEncode(fresh.map((e) => e.toJson()).toList()),
        cachedAt: now,
        expiresAt: now.add(feedCacheTtl),
      );
      return fresh;
    } on MetadataException {
      if (cached != null) {
        return _decodeSummaryList(cached.payloadJson);
      }
      rethrow;
    }
  }

  /// Fetches personalized Movie or TV recommendations for [genreIds] with Drift TTL caching.
  Future<List<MediaSummary>> getPersonalizedFeed({
    required MediaType mediaType,
    required List<int> genreIds,
    int page = 1,
    bool forceRefresh = false,
  }) async {
    if (genreIds.isEmpty) return const [];
    final sortedIds = [...genreIds.toSet()]..sort();

    if (page > 1) {
      return _tmdb.discoverByGenres(
        mediaType: mediaType,
        genreIds: sortedIds,
        page: page,
      );
    }

    final now = _now();
    final cacheKey =
        'personalized:${mediaType.storageKey}:${sortedIds.join(",")}';
    final cached = await _db.getCatalogCache(cacheKey);
    if (!forceRefresh && cached != null && cached.expiresAt.isAfter(now)) {
      return _decodeSummaryList(cached.payloadJson);
    }

    try {
      final fresh = await _tmdb.discoverByGenres(
        mediaType: mediaType,
        genreIds: sortedIds,
        page: 1,
      );
      await _db.putCatalogCache(
        cacheKey: cacheKey,
        payloadJson: jsonEncode(fresh.map((e) => e.toJson()).toList()),
        cachedAt: now,
        expiresAt: now.add(feedCacheTtl),
      );
      return fresh;
    } on MetadataException {
      if (cached != null) {
        return _decodeSummaryList(cached.payloadJson);
      }
      rethrow;
    }
  }

  /// Queries TMDB `/discover` with user-chosen Explore filters.
  Future<List<MediaSummary>> discoverWithFilter(
    DiscoverFilter filter, {
    int page = 1,
  }) {
    return _tmdb.discoverWithFilter(
      filter,
      page: page,
      now: _now().toLocal(),
    );
  }

  Future<List<MediaSummary>> search(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return const [];

    final cached = _searchCache[normalized];
    if (cached != null) return cached;

    final results = await _tmdb.searchMulti(query);
    _searchCache[normalized] = results;
    return results;
  }

  Future<MediaDetail> getDetail({
    required MediaType mediaType,
    required String externalId,
    bool forceRefresh = false,
  }) async {
    final now = _now();
    final key = 'detail_v2:${mediaType.storageKey}:$externalId';
    final cached = await _db.getCatalogCache(key);

    if (!forceRefresh && cached != null && cached.expiresAt.isAfter(now)) {
      return MediaDetail.fromJson(
        Map<String, dynamic>.from(jsonDecode(cached.payloadJson) as Map),
      );
    }

    try {
      final fresh = await _tmdb.fetchDetail(
        mediaType: mediaType,
        externalId: externalId,
      );
      await _db.putCatalogCache(
        cacheKey: key,
        payloadJson: jsonEncode(fresh.toJson()),
        cachedAt: now,
        expiresAt: now.add(detailCacheTtl),
      );
      return fresh;
    } on MetadataException {
      if (cached != null) {
        return MediaDetail.fromJson(
          Map<String, dynamic>.from(jsonDecode(cached.payloadJson) as Map),
        );
      }
      rethrow;
    }
  }

  Future<List<MediaSummary>> getRecommendations({
    required MediaType mediaType,
    required String externalId,
    int page = 1,
  }) {
    return _tmdb.fetchRecommendations(
      mediaType: mediaType,
      externalId: externalId,
      page: page,
    );
  }

  Future<List<EpisodeSummary>> getTvSeasonEpisodes({
    required String externalId,
    required int seasonNumber,
    bool forceRefresh = false,
  }) async {
    final now = _now();
    final key = 'season:$externalId:$seasonNumber';
    final cached = await _db.getCatalogCache(key);

    if (!forceRefresh && cached != null && cached.expiresAt.isAfter(now)) {
      return _decodeEpisodeList(cached.payloadJson);
    }

    try {
      final fresh = await _tmdb.fetchTvSeasonEpisodes(
        externalId: externalId,
        seasonNumber: seasonNumber,
      );
      await _db.putCatalogCache(
        cacheKey: key,
        payloadJson: jsonEncode(fresh.map((e) => e.toJson()).toList()),
        cachedAt: now,
        expiresAt: now.add(detailCacheTtl),
      );
      return fresh;
    } on MetadataException {
      if (cached != null) {
        return _decodeEpisodeList(cached.payloadJson);
      }
      rethrow;
    }
  }

  /// Adds or refreshes a show/movie in the local Drift library.
  /// For TV shows, also syncs regular season episodes while preserving watched progress.
  Future<int> addOrSyncToLibrary(
    MediaDetail detail, {
    ShowStatus initialStatus = ShowStatus.wishlist,
    bool initialFavorite = false,
    bool syncEpisodes = true,
    bool markAllAiredWatched = false,
  }) async {
    final summary = detail.summary;
    final existingBefore = await _db.findShowByExternalKey(
      summary.source,
      summary.externalId,
    );
    final showLocalId = await _db.upsertShowPreservingUserState(
      source: summary.source,
      externalId: summary.externalId,
      mediaType: summary.mediaType,
      title: summary.title,
      overview: summary.overview,
      posterPath: summary.posterPath,
      backdropPath: summary.backdropPath,
      releaseDate: summary.releaseDate,
      voteAverage: summary.voteAverage,
      voteCount: summary.voteCount,
      genreIds: MediaGenres.encodeIds(summary.genreIds),
      productionStatus: detail.statusText,
      initialStatus: initialStatus,
      initialFavorite: initialFavorite,
      syncedAt: _now(),
    );

    if (syncEpisodes && summary.mediaType == MediaType.tv) {
      final regularSeasons = detail.seasons
          .where((season) => season.seasonNumber > 0)
          .toList();

      final incomingEpisodes =
          <({int seasonNumber, int episodeNumber, String title, DateTime? airDate})>[];

      for (final season in regularSeasons) {
        try {
          final episodes = await getTvSeasonEpisodes(
            externalId: summary.externalId,
            seasonNumber: season.seasonNumber,
          );
          for (final ep in episodes) {
            incomingEpisodes.add((
              seasonNumber: ep.seasonNumber,
              episodeNumber: ep.episodeNumber,
              title: ep.title,
              airDate: ep.airDate,
            ));
          }
        } on MetadataException {
          // Keep syncing other seasons even if one season fails transiently.
        }
      }

      if (incomingEpisodes.isNotEmpty) {
        await _db.upsertEpisodesPreservingWatchState(
          showLocalId,
          incomingEpisodes,
        );
      }

      if (markAllAiredWatched) {
        await _db.setAllAiredEpisodesWatched(
          showLocalId: showLocalId,
          now: _now().toLocal(),
        );
      } else if (existingBefore?.status == ShowStatus.completed) {
        // If a previously caught-up continuing show now has newly aired
        // unwatched episodes, move it back to Watching automatically.
        final nowLocal = _now().toLocal();
        final todayEnd =
            DateTime(nowLocal.year, nowLocal.month, nowLocal.day, 23, 59, 59);
        final allEps = await _db.getEpisodesForShow(showLocalId);
        final hasNewAiredUnwatched = allEps.any((ep) {
          if (ep.seasonNumber <= 0 || ep.watched) return false;
          final air = ep.airDate;
          if (air == null) return false;
          return !air.toLocal().isAfter(todayEnd);
        });
        if (hasNewAiredUnwatched) {
          await _db.updateShowStatus(showLocalId, ShowStatus.watching);
        }
      }
    }

    return showLocalId;
  }

  /// Refreshes tracked continuing/upcoming TV shows (plus any legacy shows
  /// missing `productionStatus`) from TMDB so newly announced seasons, air dates,
  /// and returning premieres stay up to date automatically.
  Future<({int refreshedCount, int newEpisodesCount, int returnedToWatching})>
      refreshContinuingTvShows({
    bool forceRefresh = false,
    int maxShowsPerRun = 15,
  }) async {
    if (!hasTmdbCredentials) {
      return (refreshedCount: 0, newEpisodesCount: 0, returnedToWatching: 0);
    }

    final now = _now();
    final allShows = await _db.getAllShows();
    final staleCutoff = now.subtract(const Duration(hours: 12));

    final candidates = allShows.where((show) {
      if (show.mediaType != MediaType.tv) return false;
      if (show.status == ShowStatus.dropped) return false;

      final isContinuingOrUnknown = show.productionStatus == null ||
          show.productionStatus!.trim().isEmpty ||
          isContinuingProductionStatus(show.productionStatus);
      if (!isContinuingOrUnknown) return false;

      if (!forceRefresh &&
          show.lastSyncedAt != null &&
          show.lastSyncedAt!.isAfter(staleCutoff)) {
        return false;
      }
      return true;
    }).take(maxShowsPerRun).toList();

    var refreshed = 0;
    var newEpisodes = 0;
    var returnedToWatching = 0;

    for (final show in candidates) {
      try {
        final beforeEps = await _db.getEpisodesForShow(show.localId);
        final beforeStatus = show.status;
        final detail = await getDetail(
          mediaType: MediaType.tv,
          externalId: show.externalId,
          forceRefresh: forceRefresh,
        );
        await addOrSyncToLibrary(
          detail,
          initialStatus: show.status,
          initialFavorite: show.isFavorite,
          syncEpisodes: true,
        );
        final afterEps = await _db.getEpisodesForShow(show.localId);
        final updatedShow = await _db.findShowByExternalKey(
          show.source,
          show.externalId,
        );
        if (afterEps.length > beforeEps.length) {
          newEpisodes += afterEps.length - beforeEps.length;
        }
        if (beforeStatus == ShowStatus.completed &&
            updatedShow?.status == ShowStatus.watching) {
          returnedToWatching++;
        }
        refreshed++;
      } on MetadataException {
        // Offline or transient TMDB error — stop early to avoid spamming requests.
        break;
      }
    }

    return (
      refreshedCount: refreshed,
      newEpisodesCount: newEpisodes,
      returnedToWatching: returnedToWatching,
    );
  }

  /// Ensures a TV show is tracked, marks a whole season watched, and returns
  /// `(showLocalId, completedWholeSeries)`.
  Future<({int showLocalId, bool completedWholeSeries})>
      addAndMarkSeasonWatched(
    MediaDetail detail,
    int seasonNumber,
  ) async {
    final showLocalId = await addOrSyncToLibrary(
      detail,
      initialStatus: ShowStatus.watching,
      syncEpisodes: true,
    );
    await _db.setSeasonEpisodesWatched(
      showLocalId: showLocalId,
      seasonNumber: seasonNumber,
      watched: true,
      airedOnly: true,
      now: _now().toLocal(),
    );
    final completedSeries = await _syncTvStatusFromEpisodes(showLocalId);
    return (showLocalId: showLocalId, completedWholeSeries: completedSeries);
  }

  /// Ensures a TV show is tracked, marks a specific episode watched, and returns
  /// `(showLocalId, completedSeason, completedWholeSeries)`.
  Future<({int showLocalId, bool completedSeason, bool completedWholeSeries})>
      addAndMarkEpisodeWatched(
    MediaDetail detail, {
    required int seasonNumber,
    required int episodeNumber,
  }) async {
    final showLocalId = await addOrSyncToLibrary(
      detail,
      initialStatus: ShowStatus.watching,
      syncEpisodes: true,
    );
    final allEps = await _db.getEpisodesForShow(showLocalId);
    final target = allEps.where(
      (e) => e.seasonNumber == seasonNumber && e.episodeNumber == episodeNumber,
    );
    if (target.isNotEmpty) {
      await _db.setEpisodeWatched(target.first.localId, watched: true);
    }
    final refreshed = await _db.getEpisodesForShow(showLocalId);
    final seasonEps =
        refreshed.where((e) => e.seasonNumber == seasonNumber).toList();
    final completedSeason =
        seasonEps.isNotEmpty && seasonEps.every((e) => e.watched);
    final completedSeries = await _syncTvStatusFromEpisodes(showLocalId);
    return (
      showLocalId: showLocalId,
      completedSeason: completedSeason,
      completedWholeSeries: completedSeries,
    );
  }

  /// Automatically promotes a TV show between Wishlist, Watching, and Completed
  /// based on watched regular episodes (never overrides On Hold / Dropped).
  Future<bool> _syncTvStatusFromEpisodes(int showLocalId) async {
    final allEps = await _db.getEpisodesForShow(showLocalId);
    final regular = allEps.where((e) => e.seasonNumber > 0).toList();
    if (regular.isEmpty) return false;

    final watchedCount = regular.where((e) => e.watched).length;
    final allWatched = watchedCount == regular.length;
    if (allWatched) {
      await _db.updateShowStatus(showLocalId, ShowStatus.completed);
      return true;
    }
    if (watchedCount > 0) {
      await _db.updateShowStatus(showLocalId, ShowStatus.watching);
    }
    return false;
  }

  Future<void> updateStatus(int localId, ShowStatus status) {
    return _db.updateShowStatus(localId, status);
  }

  Future<void> setFavorite(int localId, {required bool isFavorite}) {
    return _db.setShowFavorite(localId, isFavorite: isFavorite);
  }

  Future<void> setEpisodeWatched(
    int episodeLocalId, {
    required bool watched,
    int? showLocalId,
  }) async {
    await _db.setEpisodeWatched(episodeLocalId, watched: watched);
    if (watched && showLocalId != null) {
      await _syncTvStatusFromEpisodes(showLocalId);
    }
  }

  Future<void> setSeasonWatched({
    required int showLocalId,
    required int seasonNumber,
    required bool watched,
  }) async {
    await _db.setSeasonEpisodesWatched(
      showLocalId: showLocalId,
      seasonNumber: seasonNumber,
      watched: watched,
      airedOnly: watched,
      now: _now().toLocal(),
    );
    if (watched) {
      await _syncTvStatusFromEpisodes(showLocalId);
    }
  }

  Future<void> markAllAiredWatched(int showLocalId) {
    return _db.setAllAiredEpisodesWatched(
      showLocalId: showLocalId,
      now: _now().toLocal(),
    );
  }

  Future<void> restoreEpisodesWatchState(
    List<({int localId, bool watched, DateTime? watchedAt})> snapshot,
  ) {
    return _db.restoreEpisodesWatchState(snapshot);
  }

  Future<void> removeFromLibrary(int localId) {
    return _db.deleteShowById(localId);
  }

  List<MediaSummary> _decodeSummaryList(String payloadJson) {
    final decoded = jsonDecode(payloadJson) as List<dynamic>;
    return decoded
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => MediaSummary.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  List<EpisodeSummary> _decodeEpisodeList(String payloadJson) {
    final decoded = jsonDecode(payloadJson) as List<dynamic>;
    return decoded
        .whereType<Map<dynamic, dynamic>>()
        .map((item) => EpisodeSummary.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}
