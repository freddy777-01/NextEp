import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/config/app_config.dart';
import 'package:nextep/core/config/app_flavor.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/models/discover_filter.dart';
import 'package:nextep/core/metadata/tmdb/tmdb_api_client.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/features/discover/presentation/widgets/discover_filter_sheet.dart';

class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter(this.onFetch);

  final Map<String, dynamic> Function(RequestOptions options) onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(onFetch(options)),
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
  final now = DateTime(2026, 12, 30);

  group('DiscoverFilter.toTmdbQueryParameters', () {
    test('builds movie discover query with genre, rating, year, language & runtime',
        () {
      const filter = DiscoverFilter(
        mediaType: MediaType.movie,
        sortBy: DiscoverSortOption.topRated,
        genreKeys: {'action', 'scifi'},
        minRating: 7.0,
        releaseEra: ReleaseEra.customYear,
        customYear: 2024,
        languageCode: 'ko',
        movieRuntime: MovieRuntimeFilter.short,
        hideTracked: true,
        applied: true,
      );

      expect(filter.isActive, isTrue);
      expect(filter.activeCount, 8);

      final params = filter.toTmdbQueryParameters(page: 2, now: now);
      expect(params['page'], 2);
      expect(params['sort_by'], 'vote_average.desc');
      expect(params['with_genres'], '28,878');
      expect(params['vote_average.gte'], 7.0);
      expect(params['vote_count.gte'], 150);
      expect(params['primary_release_date.gte'], '2024-01-01');
      expect(params['primary_release_date.lte'], '2024-12-31');
      expect(params['with_original_language'], 'ko');
      expect(params['with_runtime.lte'], 90);
    });

    test('builds TV discover query with ended status & decade range', () {
      const filter = DiscoverFilter(
        mediaType: MediaType.tv,
        sortBy: DiscoverSortOption.newest,
        genreKeys: {'scifi'},
        releaseEra: ReleaseEra.twenties,
        tvSeriesStatus: TvSeriesStatusFilter.ended,
        applied: true,
      );

      final params = filter.toTmdbQueryParameters(page: 1, now: now);
      expect(params['sort_by'], 'first_air_date.desc');
      expect(params['with_genres'], '10765');
      expect(params['first_air_date.gte'], '2020-01-01');
      expect(params['first_air_date.lte'], '2029-12-31');
      expect(params['with_status'], '3');
    });

    test('builds normalized year interval query even if startYear > endYear',
        () {
      const filter = DiscoverFilter(
        mediaType: MediaType.movie,
        releaseEra: ReleaseEra.yearRange,
        startYear: 2024,
        endYear: 2018,
        applied: true,
      );

      expect(filter.releasePeriodLabel(now: now), '2018–2024');
      final params = filter.toTmdbQueryParameters(page: 1, now: now);
      expect(params['primary_release_date.gte'], '2018-01-01');
      expect(params['primary_release_date.lte'], '2024-12-31');
    });

    test('TmdbApiClient.discoverWithFilter targets movie and tv endpoints',
        () async {
      String? lastPath;
      final dio = Dio(BaseOptions(baseUrl: TmdbApiClient.baseUrl))
        ..httpClientAdapter = _CapturingAdapter((options) {
          lastPath = options.path;
          return {
            'results': [
              {
                'id': 77,
                'name': 'Complete Sci-Fi Series',
                'first_air_date': '2023-05-01',
                'genre_ids': [10765],
              },
            ],
          };
        });

      final client = TmdbApiClient(
        config: const AppConfig(
          flavor: AppFlavor.dev,
          tmdbApiKey: 'k',
          tmdbReadAccessToken: 't',
          tvdbApiKey: '',
          dropboxAppKey: '',
        ),
        dio: dio,
      );

      final items = await client.discoverWithFilter(
        const DiscoverFilter(
          mediaType: MediaType.tv,
          tvSeriesStatus: TvSeriesStatusFilter.ended,
          applied: true,
        ),
        now: now,
      );
      expect(lastPath, '/discover/tv');
      expect(items.single.title, 'Complete Sci-Fi Series');
      expect(items.single.mediaType, MediaType.tv);
    });
  });

  group('DiscoverFilterSheetContent UI', () {
    testWidgets(
        'keeps More Filters collapsed initially and returns selected filter on Apply',
        (tester) async {
      DiscoverFilter? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showDiscoverFilterSheet(
                    context,
                    initialFilter: const DiscoverFilter(),
                  );
                },
                child: const Text('Open Filters'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Filters'));
      await tester.pumpAndSettle();

      // Core controls visible; advanced filters collapsed to keep UI calm.
      expect(find.text('Filter Explore'), findsOneWidget);
      expect(find.text('Hide Already in My Library'), findsNothing);

      // Pick Sci-Fi genre and 7.0+ rating.
      await tester.tap(find.text('Sci-Fi'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('★ 7.0+'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('★ 7.0+'));
      await tester.pumpAndSettle();

      // Scroll to More Filters, confirm it starts collapsed, then expand it.
      await tester.scrollUntilVisible(
        find.text('More Filters'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('More Filters'), findsOneWidget);
      expect(find.text('Hide Already in My Library'), findsNothing);
      await tester.tap(find.text('More Filters'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Hide Already in My Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide Already in My Library'));
      await tester.pumpAndSettle();

      // Apply filters.
      await tester.tap(find.text('Apply Filters (3)'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.isActive, isTrue);
      expect(result!.genreKeys, {'scifi'});
      expect(result!.minRating, 7.0);
      expect(result!.hideTracked, isTrue);
    });
  });
}
