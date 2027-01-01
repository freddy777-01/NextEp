import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../config/app_config.dart';
import '../../database/tables/shows_table.dart';
import '../models/discover_filter.dart';
import '../models/media_models.dart';
import 'tmdb_rate_limit_interceptor.dart';

/// HTTP client for TMDB v3 metadata endpoints.
class TmdbApiClient {
  TmdbApiClient({
    required AppConfig config,
    Dio? dio,
  })  : _config = config,
        _dio = dio ?? _createDefaultDio(config);

  static const String baseUrl = 'https://api.themoviedb.org/3';

  final AppConfig _config;
  final Dio _dio;

  static Dio _createDefaultDio(AppConfig config) {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Accept': 'application/json',
          if (config.tmdbReadAccessToken.isNotEmpty)
            'Authorization': 'Bearer ${config.tmdbReadAccessToken}',
        },
      ),
    );
    dio.interceptors.add(TmdbRateLimitInterceptor(dio: dio));
    return dio;
  }

  bool get hasCredentials => _config.hasTmdbCredentials;

  Future<List<MediaSummary>> fetchCatalogFeed(
    CatalogFeedType feed, {
    int page = 1,
  }) async {
    return switch (feed) {
      CatalogFeedType.trendingMovies => _fetchList(
          '/trending/movie/week',
          forcedType: MediaType.movie,
          page: page,
        ),
      CatalogFeedType.upcomingMovies => _fetchUpcomingMovies(page: page),
      CatalogFeedType.popularMovies => _fetchList(
          '/movie/popular',
          forcedType: MediaType.movie,
          page: page,
        ),
      CatalogFeedType.topRatedMovies => _fetchList(
          '/movie/top_rated',
          forcedType: MediaType.movie,
          page: page,
        ),
      CatalogFeedType.trendingTv => _fetchList(
          '/trending/tv/week',
          forcedType: MediaType.tv,
          page: page,
        ),
      CatalogFeedType.onTheAirTv => _fetchList(
          '/tv/on_the_air',
          forcedType: MediaType.tv,
          page: page,
        ),
      CatalogFeedType.popularTv => _fetchList(
          '/tv/popular',
          forcedType: MediaType.tv,
          page: page,
        ),
    };
  }

  Future<List<MediaSummary>> searchMulti(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final json = await _getJson(
      '/search/multi',
      queryParameters: {
        'query': trimmed,
        'include_adult': false,
        'language': 'en-US',
        'page': 1,
      },
    );

    final results = (json['results'] as List<dynamic>? ?? const []);
    final items = <MediaSummary>[];
    for (final raw in results) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final rawType = map['media_type'] as String?;
      if (rawType != 'movie' && rawType != 'tv') continue;
      items.add(
        _parseSummary(
          map,
          forcedType: rawType == 'movie' ? MediaType.movie : MediaType.tv,
        ),
      );
    }
    return items;
  }

  Future<MediaDetail> fetchDetail({
    required MediaType mediaType,
    required String externalId,
  }) async {
    final path =
        mediaType == MediaType.movie ? '/movie/$externalId' : '/tv/$externalId';
    final json = await _getJson(
      path,
      queryParameters: {
        'language': 'en-US',
        'append_to_response': 'videos,credits,recommendations',
      },
    );

    final summary = _parseSummary(json, forcedType: mediaType);
    final genres = (json['genres'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((g) => g['name'] as String?)
        .whereType<String>()
        .toList();

    int? runtimeMinutes;
    if (mediaType == MediaType.movie) {
      runtimeMinutes = (json['runtime'] as num?)?.toInt();
    } else {
      final runtimes = (json['episode_run_time'] as List<dynamic>? ?? const []);
      if (runtimes.isNotEmpty && runtimes.first is num) {
        runtimeMinutes = (runtimes.first as num).toInt();
      }
    }

    final seasons = mediaType == MediaType.tv
        ? (json['seasons'] as List<dynamic>? ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((raw) => _parseSeason(Map<String, dynamic>.from(raw)))
            .where((season) => season.seasonNumber >= 0)
            .toList()
        : const <SeasonSummary>[];

    // Production countries (with origin_country ISO fallback)
    final prodCountries =
        (json['production_countries'] as List<dynamic>? ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((c) => _nonEmpty(c['name'] as String?))
            .whereType<String>()
            .toList();
    final originCountries = prodCountries.isNotEmpty
        ? prodCountries
        : (json['origin_country'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList();

    // Spoken languages
    final spokenLanguages =
        (json['spoken_languages'] as List<dynamic>? ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map(
              (l) => _nonEmpty(l['english_name'] as String?) ??
                  _nonEmpty(l['name'] as String?),
            )
            .whereType<String>()
            .toList();

    // Studios / Networks
    final networks = mediaType == MediaType.tv
        ? (json['networks'] as List<dynamic>? ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((n) => _nonEmpty(n['name'] as String?))
            .whereType<String>()
            .toList()
        : const <String>[];
    final companies =
        (json['production_companies'] as List<dynamic>? ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((c) => _nonEmpty(c['name'] as String?))
            .whereType<String>()
            .toList();
    final studios = (networks.isNotEmpty ? networks : companies).take(3).toList();

    // Credits (Cast + Directors/Creators)
    final credits = json['credits'] is Map
        ? Map<String, dynamic>.from(json['credits'] as Map)
        : const <String, dynamic>{};
    final cast = (credits['cast'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .take(16)
        .map((raw) {
          final map = Map<String, dynamic>.from(raw);
          return CastMember(
            id: map['id']?.toString() ?? '',
            name: _nonEmpty(map['name'] as String?) ?? 'Unknown',
            character: _nonEmpty(map['character'] as String?) ?? '',
            profilePath: _nonEmpty(map['profile_path'] as String?),
          );
        })
        .toList();

    final creatorsOrDirectors = <String>[];
    if (mediaType == MediaType.movie) {
      for (final raw in (credits['crew'] as List<dynamic>? ?? const [])) {
        if (raw is! Map) continue;
        if (raw['job'] == 'Director') {
          final name = _nonEmpty(raw['name'] as String?);
          if (name != null && !creatorsOrDirectors.contains(name)) {
            creatorsOrDirectors.add(name);
          }
        }
      }
    } else {
      for (final raw in (json['created_by'] as List<dynamic>? ?? const [])) {
        if (raw is! Map) continue;
        final name = _nonEmpty(raw['name'] as String?);
        if (name != null && !creatorsOrDirectors.contains(name)) {
          creatorsOrDirectors.add(name);
        }
      }
    }

    // Videos (YouTube trailers & teasers prioritized)
    final videosMap = json['videos'] is Map
        ? Map<String, dynamic>.from(json['videos'] as Map)
        : const <String, dynamic>{};
    final parsedVideos = (videosMap['results'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((raw) {
          final map = Map<String, dynamic>.from(raw);
          return MediaVideo(
            key: _nonEmpty(map['key'] as String?) ?? '',
            name: _nonEmpty(map['name'] as String?) ?? 'Trailer',
            type: _nonEmpty(map['type'] as String?) ?? 'Video',
            site: _nonEmpty(map['site'] as String?) ?? '',
            official: map['official'] as bool? ?? false,
          );
        })
        .where((v) => v.isYouTube && v.key.isNotEmpty)
        .toList()
      ..sort((a, b) => _videoPriority(a).compareTo(_videoPriority(b)));

    // Recommendations
    final recsMap = json['recommendations'] is Map
        ? Map<String, dynamic>.from(json['recommendations'] as Map)
        : const <String, dynamic>{};
    final recommendations = (recsMap['results'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .take(12)
        .map(
          (raw) => _parseSummary(
            Map<String, dynamic>.from(raw),
            forcedType: mediaType,
          ),
        )
        .toList();

    final rawNextEpisode =
        mediaType == MediaType.tv ? json['next_episode_to_air'] : null;
    final nextEpisodeToAir = rawNextEpisode is Map
        ? _parseEpisode(Map<String, dynamic>.from(rawNextEpisode))
        : null;

    return MediaDetail(
      summary: summary,
      genres: genres,
      runtimeMinutes: runtimeMinutes,
      statusText: json['status'] as String?,
      tagline: _nonEmpty(json['tagline'] as String?),
      numberOfSeasons: (json['number_of_seasons'] as num?)?.toInt(),
      numberOfEpisodes: (json['number_of_episodes'] as num?)?.toInt(),
      nextEpisodeToAir: nextEpisodeToAir,
      seasons: seasons,
      originCountries: originCountries,
      spokenLanguages: spokenLanguages,
      productionCompanies: studios,
      creatorsOrDirectors: creatorsOrDirectors,
      cast: cast,
      videos: parsedVideos.take(8).toList(),
      recommendations: recommendations,
    );
  }

  static int _videoPriority(MediaVideo video) {
    final type = video.type.toLowerCase();
    final base = switch (type) {
      'trailer' => 0,
      'teaser' => 2,
      'clip' => 4,
      _ => 6,
    };
    return base + (video.official ? 0 : 1);
  }

  Future<List<MediaSummary>> fetchRecommendations({
    required MediaType mediaType,
    required String externalId,
    int page = 1,
  }) async {
    final path = mediaType == MediaType.movie
        ? '/movie/$externalId/recommendations'
        : '/tv/$externalId/recommendations';
    return _fetchList(path, forcedType: mediaType, page: page);
  }

  Future<List<EpisodeSummary>> fetchTvSeasonEpisodes({
    required String externalId,
    required int seasonNumber,
  }) async {
    final json = await _getJson(
      '/tv/$externalId/season/$seasonNumber',
      queryParameters: {'language': 'en-US'},
    );

    final rawEpisodes = (json['episodes'] as List<dynamic>? ?? const []);
    return rawEpisodes
        .whereType<Map<dynamic, dynamic>>()
        .map((raw) => _parseEpisode(Map<String, dynamic>.from(raw)))
        .toList();
  }

  Future<List<MediaSummary>> fetchUpcomingMoviesByWindow(
    UpcomingWindow window, {
    int page = 1,
    DateTime? now,
  }) async {
    final range = window.dateRange(now ?? DateTime.now());
    final params = <String, dynamic>{
      'language': 'en-US',
      'page': page,
      'include_adult': false,
      'sort_by': 'popularity.desc',
      'primary_release_date.gte': UpcomingWindow.formatIsoDate(range.start),
      if (range.end != null)
        'primary_release_date.lte': UpcomingWindow.formatIsoDate(range.end!),
    };

    final json = await _getJson('/discover/movie', queryParameters: params);
    final results = (json['results'] as List<dynamic>? ?? const []);
    return results
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (raw) => _parseSummary(
            Map<String, dynamic>.from(raw),
            forcedType: MediaType.movie,
          ),
        )
        .toList();
  }

  /// Discovers movies or TV shows matching any of the supplied TMDB [genreIds].
  Future<List<MediaSummary>> discoverByGenres({
    required MediaType mediaType,
    required List<int> genreIds,
    int page = 1,
  }) async {
    if (genreIds.isEmpty) return const [];
    final path =
        mediaType == MediaType.movie ? '/discover/movie' : '/discover/tv';
    final json = await _getJson(
      path,
      queryParameters: {
        'language': 'en-US',
        'page': page,
        'include_adult': false,
        'sort_by': 'popularity.desc',
        'vote_count.gte': 120,
        'with_genres': genreIds.join('|'),
      },
    );

    final results = (json['results'] as List<dynamic>? ?? const []);
    return results
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (raw) => _parseSummary(
            Map<String, dynamic>.from(raw),
            forcedType: mediaType,
          ),
        )
        .toList();
  }

  /// Queries TMDB `/discover/movie` or `/discover/tv` using a [DiscoverFilter].
  Future<List<MediaSummary>> discoverWithFilter(
    DiscoverFilter filter, {
    int page = 1,
    DateTime? now,
  }) async {
    final path = filter.mediaType == MediaType.movie
        ? '/discover/movie'
        : '/discover/tv';
    final json = await _getJson(
      path,
      queryParameters: filter.toTmdbQueryParameters(page: page, now: now),
    );
    final results = (json['results'] as List<dynamic>? ?? const []);
    return results
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (raw) => _parseSummary(
            Map<String, dynamic>.from(raw),
            forcedType: filter.mediaType,
          ),
        )
        .toList();
  }

  Future<List<MediaSummary>> _fetchUpcomingMovies({int page = 1}) {
    return fetchUpcomingMoviesByWindow(UpcomingWindow.all, page: page);
  }

  Future<List<MediaSummary>> _fetchList(
    String path, {
    required MediaType forcedType,
    int page = 1,
  }) async {
    final json = await _getJson(
      path,
      queryParameters: {'language': 'en-US', 'page': page},
    );

    final results = (json['results'] as List<dynamic>? ?? const []);
    return results
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (raw) => _parseSummary(
            Map<String, dynamic>.from(raw),
            forcedType: forcedType,
          ),
        )
        .toList();
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    if (!hasCredentials) {
      throw const MetadataException(
        kDebugMode
            ? 'TMDB credentials are not configured. Run with --dart-define-from-file=config/env.dev.json.'
            : 'Unable to load the movie & TV catalog right now. Please try again later.',
        isMissingCredentials: true,
      );
    }

    final mergedParams = <String, dynamic>{
      ...?queryParameters,
      if (_config.tmdbReadAccessToken.isEmpty && _config.tmdbApiKey.isNotEmpty)
        'api_key': _config.tmdbApiKey,
    };

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: mergedParams,
      );
      final data = response.data;
      if (data == null) {
        throw const MetadataException('Empty response received from TMDB.');
      }
      return data;
    } on DioException catch (err) {
      final statusCode = err.response?.statusCode;
      if (statusCode == 401) {
        throw const MetadataException(
          'TMDB rejected the API credentials (401 Unauthorized).',
          statusCode: 401,
        );
      }
      if (statusCode == 429) {
        throw const MetadataException(
          'TMDB rate limit reached. Please try again in a moment.',
          statusCode: 429,
          isRateLimited: true,
        );
      }
      throw MetadataException(
        err.message ?? 'Could not reach TMDB.',
        statusCode: statusCode,
      );
    }
  }

  static MediaSummary _parseSummary(
    Map<String, dynamic> json, {
    required MediaType forcedType,
  }) {
    final id = json['id']?.toString() ?? '';
    final title = forcedType == MediaType.movie
        ? (json['title'] as String? ?? json['original_title'] as String? ?? '')
        : (json['name'] as String? ?? json['original_name'] as String? ?? '');
    final rawDate = forcedType == MediaType.movie
        ? json['release_date'] as String?
        : json['first_air_date'] as String?;

    final rawGenreIds = (json['genre_ids'] as List<dynamic>? ?? const [])
        .whereType<num>()
        .map((e) => e.toInt())
        .toList();
    final detailGenreIds = rawGenreIds.isNotEmpty
        ? rawGenreIds
        : (json['genres'] as List<dynamic>? ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((g) => (g['id'] as num?)?.toInt())
            .whereType<int>()
            .toList();

    return MediaSummary(
      source: MediaSource.tmdb,
      externalId: id,
      mediaType: forcedType,
      title: title.isEmpty ? 'Untitled' : title,
      overview: json['overview'] as String? ?? '',
      posterPath: _nonEmpty(json['poster_path'] as String?),
      backdropPath: _nonEmpty(json['backdrop_path'] as String?),
      releaseDate: _parseDate(rawDate),
      voteAverage: (json['vote_average'] as num?)?.toDouble(),
      voteCount: (json['vote_count'] as num?)?.toInt() ?? 0,
      genreIds: detailGenreIds,
    );
  }

  static SeasonSummary _parseSeason(Map<String, dynamic> json) {
    final number = (json['season_number'] as num?)?.toInt() ?? 0;
    return SeasonSummary(
      seasonNumber: number,
      name: _nonEmpty(json['name'] as String?) ?? 'Season $number',
      overview: json['overview'] as String? ?? '',
      posterPath: _nonEmpty(json['poster_path'] as String?),
      airDate: _parseDate(json['air_date'] as String?),
      episodeCount: (json['episode_count'] as num?)?.toInt() ?? 0,
    );
  }

  static EpisodeSummary _parseEpisode(Map<String, dynamic> json) {
    final number = (json['episode_number'] as num?)?.toInt() ?? 0;
    return EpisodeSummary(
      seasonNumber: (json['season_number'] as num?)?.toInt() ?? 0,
      episodeNumber: number,
      title: _nonEmpty(json['name'] as String?) ?? 'Episode $number',
      overview: json['overview'] as String? ?? '',
      airDate: _parseDate(json['air_date'] as String?),
      stillPath: _nonEmpty(json['still_path'] as String?),
      runtimeMinutes: (json['runtime'] as num?)?.toInt(),
    );
  }

  static DateTime? _parseDate(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return DateTime.tryParse(value.trim());
  }

  static String? _nonEmpty(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
