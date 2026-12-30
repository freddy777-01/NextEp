import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/config/app_config.dart';
import 'package:nextep/core/config/app_flavor.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/metadata_repository.dart';
import 'package:nextep/core/metadata/models/media_models.dart';
import 'package:nextep/core/metadata/tmdb/tmdb_api_client.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/features/tracking/data/favorite_nudge_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({
        'episodes': [
          {
            'season_number': 1,
            'episode_number': 1,
            'name': 'Pilot',
            'air_date': '2025-01-01',
          },
          {
            'season_number': 1,
            'episode_number': 2,
            'name': 'Finale',
            'air_date': '2025-01-08',
          },
        ],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final now = DateTime(2026, 12, 30, 14);

  Show makeShow({
    required int id,
    required String title,
    MediaType mediaType = MediaType.movie,
    ShowStatus status = ShowStatus.wishlist,
    bool isFavorite = true,
    DateTime? releaseDate,
    DateTime? lastSyncedAt,
  }) {
    return Show(
      localId: id,
      source: MediaSource.tmdb,
      externalId: 'ext_$id',
      mediaType: mediaType,
      title: title,
      overview: '',
      posterPath: null,
      backdropPath: null,
      releaseDate: releaseDate,
      voteAverage: 8.0,
      voteCount: 300,
      isFavorite: isFavorite,
      genreIds: '28',
      status: status,
      lastSyncedAt: lastSyncedAt ?? now,
    );
  }

  group('selectFavoriteNudge', () {
    test('does not nudge before 5-day wait for an older released movie', () {
      final movie = makeShow(
        id: 1,
        title: 'Inception',
        releaseDate: DateTime(2010, 7, 16),
        lastSyncedAt: now.subtract(const Duration(days: 2)),
      );

      final nudge = selectFavoriteNudge(
        shows: [movie],
        episodes: const [],
        mediaType: MediaType.movie,
        now: now,
        favoritedAtByKey: {
          'tmdb:movie:ext_1': now.subtract(const Duration(days: 2)),
        },
      );
      expect(nudge, isNull);
    });

    test('nudges after 5+ days in Wishlist for an unwatched favorite movie', () {
      final movie = makeShow(
        id: 1,
        title: 'Inception',
        releaseDate: DateTime(2010, 7, 16),
      );

      final nudge = selectFavoriteNudge(
        shows: [movie],
        episodes: const [],
        mediaType: MediaType.movie,
        now: now,
        favoritedAtByKey: {
          'tmdb:movie:ext_1': now.subtract(const Duration(days: 6)),
        },
      );
      expect(nudge, isNotNull);
      expect(nudge!.show.title, 'Inception');
      expect(nudge.reason, FavoriteNudgeReason.waitingInWishlist);
    });

    test('never nudges unreleased movie, then nudges immediately on release day',
        () {
      final upcoming = makeShow(
        id: 2,
        title: 'Dune: Part Three',
        releaseDate: DateTime(2027, 1, 5),
      );

      // Before release date -> null
      expect(
        selectFavoriteNudge(
          shows: [upcoming],
          episodes: const [],
          mediaType: MediaType.movie,
          now: DateTime(2027, 1, 4, 12),
          favoritedAtByKey: {'tmdb:movie:ext_2': DateTime(2026, 12, 1)},
        ),
        isNull,
      );

      // On release date -> newlyReleased spotlight
      final releasedNudge = selectFavoriteNudge(
        shows: [upcoming],
        episodes: const [],
        mediaType: MediaType.movie,
        now: DateTime(2027, 1, 5, 12),
        favoritedAtByKey: {'tmdb:movie:ext_2': DateTime(2026, 12, 1)},
      );
      expect(releasedNudge, isNotNull);
      expect(releasedNudge!.reason, FavoriteNudgeReason.newlyReleased);
    });

    test('honors 7-day snooze cooldown and ignores completed movies', () {
      final waiting = makeShow(
        id: 1,
        title: 'Inception',
        releaseDate: DateTime(2010, 7, 16),
      );
      final completed = makeShow(
        id: 2,
        title: 'Interstellar',
        status: ShowStatus.completed,
        releaseDate: DateTime(2014, 11, 7),
      );

      // Snoozed -> null
      expect(
        selectFavoriteNudge(
          shows: [waiting, completed],
          episodes: const [],
          mediaType: MediaType.movie,
          now: now,
          snoozedUntil: now.add(const Duration(days: 3)),
          favoritedAtByKey: {
            'tmdb:movie:ext_1': now.subtract(const Duration(days: 10)),
            'tmdb:movie:ext_2': now.subtract(const Duration(days: 10)),
          },
        ),
        isNull,
      );

      // Completed only -> null
      expect(
        selectFavoriteNudge(
          shows: [completed],
          episodes: const [],
          mediaType: MediaType.movie,
          now: now,
          favoritedAtByKey: {
            'tmdb:movie:ext_2': now.subtract(const Duration(days: 10)),
          },
        ),
        isNull,
      );
    });
  });

  group('FavoriteNudgeController persistence', () {
    test('persists favoritedAt timestamps and 7-day snooze', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final c1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c1.dispose);

      await c1
          .read(favoriteNudgeControllerProvider.notifier)
          .recordFavorited('tmdb:movie:99', at: now);
      await c1
          .read(favoriteNudgeControllerProvider.notifier)
          .snooze(MediaType.movie, now: now);

      final c2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c2.dispose);

      final loaded = c2.read(favoriteNudgeControllerProvider);
      expect(loaded.favoritedAtByKey['tmdb:movie:99'], now);
      expect(
        loaded.snoozeFor(MediaType.movie),
        now.add(const Duration(days: 7)),
      );
    });
  });

  group('Instant untracked episode & season tracking', () {
    test('auto-adds show and promotes Wishlist -> Watching -> Completed',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final dio = Dio(BaseOptions(baseUrl: TmdbApiClient.baseUrl))
        ..httpClientAdapter = _StubAdapter();
      final client = TmdbApiClient(
        config: const AppConfig(
          flavor: AppFlavor.dev,
          tmdbApiKey: 'key',
          tmdbReadAccessToken: 'token',
          tvdbApiKey: '',
          dropboxAppKey: '',
        ),
        dio: dio,
      );
      final repo = MetadataRepository(database: db, tmdbClient: client);

      const detail = MediaDetail(
        summary: MediaSummary(
          source: MediaSource.tmdb,
          externalId: 'badlands',
          mediaType: MediaType.tv,
          title: 'Into the Badlands',
        ),
        seasons: [
          SeasonSummary(seasonNumber: 1, name: 'Season 1', episodeCount: 2),
        ],
      );

      // Checking Episode 1 on an untracked show auto-adds it as Watching.
      final ep1Res = await repo.addAndMarkEpisodeWatched(
        detail,
        seasonNumber: 1,
        episodeNumber: 1,
      );
      expect(ep1Res.completedSeason, isFalse);
      expect(ep1Res.completedWholeSeries, isFalse);

      final afterEp1 =
          await db.findShowByExternalKey(MediaSource.tmdb, 'badlands');
      expect(afterEp1, isNotNull);
      expect(afterEp1!.status, ShowStatus.watching);

      // Marking the whole season watched promotes the show to Completed.
      final seasonRes = await repo.addAndMarkSeasonWatched(detail, 1);
      expect(seasonRes.completedWholeSeries, isTrue);

      final afterSeason =
          await db.findShowByExternalKey(MediaSource.tmdb, 'badlands');
      expect(afterSeason!.status, ShowStatus.completed);
    });
  });
}
