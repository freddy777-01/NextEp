import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/config/app_config.dart';
import 'package:nextep/core/config/app_flavor.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/models/media_models.dart';
import 'package:nextep/core/metadata/tmdb/tmdb_api_client.dart';
import 'package:nextep/core/metadata/tmdb/tmdb_rate_limit_interceptor.dart';

typedef _MockResponder = ResponseBody Function(RequestOptions options);

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.responder);

  final _MockResponder responder;
  int requestCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  Map<String, dynamic> body, {
  int statusCode = 200,
  Map<String, List<String>>? headers,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...?headers,
    },
  );
}

void main() {
  const testConfig = AppConfig(
    flavor: AppFlavor.dev,
    tmdbApiKey: '',
    tmdbReadAccessToken: 'test-bearer-token',
    tvdbApiKey: '',
    dropboxAppKey: '',
  );

  test('parses multi-search results and filters out person entries', () async {
    final adapter = _FakeHttpAdapter((options) {
      expect(options.path, '/search/multi');
      return _jsonResponse({
        'results': [
          {
            'id': 693134,
            'media_type': 'movie',
            'title': 'Dune: Part Two',
            'overview': 'Paul Atreides unites with the Fremen.',
            'poster_path': '/dune2.jpg',
            'release_date': '2024-02-27',
            'vote_average': 8.3,
            'vote_count': 5400,
          },
          {
            'id': 999,
            'media_type': 'person',
            'name': 'Denis Villeneuve',
          },
          {
            'id': 95396,
            'media_type': 'tv',
            'name': 'Severance',
            'overview': 'Mark leads a team of office workers.',
            'poster_path': '/sev.jpg',
            'first_air_date': '2022-02-17',
            'vote_average': 8.4,
            'vote_count': 1900,
          },
        ],
      });
    });

    final dio = Dio(BaseOptions(baseUrl: TmdbApiClient.baseUrl))
      ..httpClientAdapter = adapter;
    final client = TmdbApiClient(config: testConfig, dio: dio);

    final results = await client.searchMulti('dune');
    expect(results, hasLength(2));
    expect(results.first.mediaType, MediaType.movie);
    expect(results.first.title, 'Dune: Part Two');
    expect(results.first.releaseYear, 2024);
    expect(results.last.mediaType, MediaType.tv);
    expect(results.last.title, 'Severance');
  });

  test('retries HTTP 429 rate-limit response and succeeds', () async {
    final delays = <Duration>[];
    var call = 0;

    final adapter = _FakeHttpAdapter((options) {
      call++;
      if (call == 1) {
        return _jsonResponse(
          {'status_message': 'Too Many Requests'},
          statusCode: 429,
          headers: {
            'retry-after': ['1'],
          },
        );
      }
      return _jsonResponse({
        'results': [
          {
            'id': 101,
            'title': 'Inception',
            'overview': 'Dream heist.',
            'release_date': '2010-07-16',
            'vote_average': 8.4,
            'vote_count': 36000,
          },
        ],
      });
    });

    final dio = Dio(BaseOptions(baseUrl: TmdbApiClient.baseUrl))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      TmdbRateLimitInterceptor(
        dio: dio,
        delay: (duration) async => delays.add(duration),
      ),
    );

    final client = TmdbApiClient(config: testConfig, dio: dio);
    final movies = await client.fetchCatalogFeed(CatalogFeedType.popularMovies);

    expect(adapter.requestCount, 2);
    expect(delays, [const Duration(seconds: 1)]);
    expect(movies, hasLength(1));
    expect(movies.first.title, 'Inception');
  });

  test('fetchDetail parses trailers, cast, directors, countries, and studios',
      () async {
    final adapter = _FakeHttpAdapter((options) {
      expect(options.path, '/movie/101');
      expect(
        options.queryParameters['append_to_response'],
        'videos,credits,recommendations',
      );
      return _jsonResponse({
        'id': 101,
        'title': 'Inception',
        'overview': 'A thief enters dreams.',
        'release_date': '2010-07-16',
        'runtime': 148,
        'status': 'Released',
        'tagline': 'Your mind is the scene of the crime.',
        'vote_average': 8.4,
        'vote_count': 36000,
        'genres': [
          {'id': 28, 'name': 'Action'},
        ],
        'production_countries': [
          {'iso_3166_1': 'US', 'name': 'United States of America'},
          {'iso_3166_1': 'GB', 'name': 'United Kingdom'},
        ],
        'spoken_languages': [
          {'english_name': 'English'},
        ],
        'production_companies': [
          {'name': 'Syncopy'},
        ],
        'credits': {
          'cast': [
            {
              'id': 6193,
              'name': 'Leonardo DiCaprio',
              'character': 'Cobb',
              'profile_path': '/leo.jpg',
            },
          ],
          'crew': [
            {'name': 'Christopher Nolan', 'job': 'Director'},
          ],
        },
        'videos': {
          'results': [
            {
              'key': 'teaserKey',
              'name': 'Teaser',
              'type': 'Teaser',
              'site': 'YouTube',
              'official': true,
            },
            {
              'key': 'trailerKey',
              'name': 'Official Trailer',
              'type': 'Trailer',
              'site': 'YouTube',
              'official': true,
            },
          ],
        },
        'recommendations': {
          'results': [
            {
              'id': 157336,
              'title': 'Interstellar',
              'release_date': '2014-11-05',
              'vote_average': 8.4,
              'vote_count': 35000,
            },
          ],
        },
      });
    });

    final dio = Dio(BaseOptions(baseUrl: TmdbApiClient.baseUrl))
      ..httpClientAdapter = adapter;
    final client = TmdbApiClient(config: testConfig, dio: dio);

    final detail = await client.fetchDetail(
      mediaType: MediaType.movie,
      externalId: '101',
    );

    expect(detail.originCountries, ['United States of America', 'United Kingdom']);
    expect(detail.spokenLanguages, ['English']);
    expect(detail.productionCompanies, ['Syncopy']);
    expect(detail.creatorsOrDirectors, ['Christopher Nolan']);
    expect(detail.cast, hasLength(1));
    expect(detail.cast.first.name, 'Leonardo DiCaprio');
    expect(detail.primaryTrailer?.key, 'trailerKey');
    expect(detail.recommendations.first.title, 'Interstellar');
  });

  test('parses TV next_episode_to_air and round-trips through MediaDetail JSON',
      () async {
    final adapter = _FakeHttpAdapter((options) {
      expect(options.path, '/tv/124364');
      return _jsonResponse({
        'id': 124364,
        'name': 'FROM',
        'overview': 'A nightmarish town.',
        'first_air_date': '2022-02-20',
        'status': 'Returning Series',
        'number_of_seasons': 5,
        'number_of_episodes': 40,
        'next_episode_to_air': {
          'season_number': 5,
          'episode_number': 1,
          'name': 'The Way Out',
          'overview': 'Season 5 premiere.',
          'air_date': '2027-04-18',
          'still_path': '/from_s5e1.jpg',
          'runtime': 52,
        },
        'seasons': [
          {
            'season_number': 1,
            'name': 'Season 1',
            'air_date': '2022-02-20',
            'episode_count': 10,
          },
          {
            'season_number': 5,
            'name': 'Season 5',
            'air_date': null,
            'episode_count': 0,
          },
        ],
      });
    });

    final dio = Dio(BaseOptions(baseUrl: TmdbApiClient.baseUrl))
      ..httpClientAdapter = adapter;
    final client = TmdbApiClient(config: testConfig, dio: dio);

    final detail = await client.fetchDetail(
      mediaType: MediaType.tv,
      externalId: '124364',
    );

    expect(detail.nextEpisodeToAir, isNotNull);
    expect(detail.nextEpisodeToAir!.seasonNumber, 5);
    expect(detail.nextEpisodeToAir!.episodeNumber, 1);
    expect(detail.nextEpisodeToAir!.title, 'The Way Out');
    expect(detail.nextEpisodeToAir!.airDate, DateTime(2027, 4, 18));
    expect(detail.nextEpisodeToAir!.runtimeMinutes, 52);

    final roundTrip = MediaDetail.fromJson(detail.toJson());
    expect(roundTrip.nextEpisodeToAir, isNotNull);
    expect(roundTrip.nextEpisodeToAir!.seasonNumber, 5);
    expect(roundTrip.nextEpisodeToAir!.episodeNumber, 1);
    expect(roundTrip.nextEpisodeToAir!.title, 'The Way Out');
    expect(roundTrip.nextEpisodeToAir!.airDate, DateTime(2027, 4, 18));
  });
}
