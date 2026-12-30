import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/config/app_config.dart';
import 'package:nextep/core/config/app_flavor.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/metadata/metadata_repository.dart';
import 'package:nextep/core/metadata/models/media_models.dart';
import 'package:nextep/core/metadata/tmdb/tmdb_api_client.dart';

class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter(this.onFetch);

  final Map<String, dynamic> Function(RequestOptions options) onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = onFetch(options);
    return ResponseBody.fromString(
      jsonEncode(data),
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
  group('UpcomingWindow date ranges', () {
    test('handles year rollover cleanly from Dec 30, 2026', () {
      final now = DateTime(2026, 12, 30, 15);

      final all = UpcomingWindow.all.dateRange(now);
      expect(UpcomingWindow.formatIsoDate(all.start), '2026-12-31');
      expect(all.end, isNull);

      final week = UpcomingWindow.nextWeek.dateRange(now);
      expect(UpcomingWindow.formatIsoDate(week.start), '2026-12-31');
      expect(UpcomingWindow.formatIsoDate(week.end!), '2027-01-06');

      final thisMonth = UpcomingWindow.thisMonth.dateRange(now);
      expect(UpcomingWindow.formatIsoDate(thisMonth.start), '2026-12-31');
      expect(UpcomingWindow.formatIsoDate(thisMonth.end!), '2026-12-31');

      final nextMonth = UpcomingWindow.nextMonth.dateRange(now);
      expect(UpcomingWindow.formatIsoDate(nextMonth.start), '2027-01-01');
      expect(UpcomingWindow.formatIsoDate(nextMonth.end!), '2027-01-31');

      final next2 = UpcomingWindow.next2Months.dateRange(now);
      expect(UpcomingWindow.formatIsoDate(next2.start), '2026-12-31');
      expect(UpcomingWindow.formatIsoDate(next2.end!), '2027-02-28');
    });

    test('clamps thisMonth on the very last day of the month', () {
      final dec31 = DateTime(2026, 12, 31, 10);
      final range = UpcomingWindow.thisMonth.dateRange(dec31);
      expect(UpcomingWindow.formatIsoDate(range.start), '2026-12-31');
      expect(UpcomingWindow.formatIsoDate(range.end!), '2026-12-31');
    });
  });

  group('UpcomingWindow API & Repository caching', () {
    test('sends gte/lte query params and caches each window independently',
        () async {
      final requestedParams = <Map<String, dynamic>>[];
      final dio = Dio(BaseOptions(baseUrl: TmdbApiClient.baseUrl))
        ..httpClientAdapter = _CapturingAdapter((options) {
          requestedParams.add(Map<String, dynamic>.from(options.queryParameters));
          return {
            'results': [
              {
                'id': 501,
                'title': 'Future Release',
                'release_date': '2027-01-15',
                'genre_ids': [878, 28],
              },
            ],
          };
        });

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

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

      final repo = MetadataRepository(
        database: db,
        tmdbClient: client,
        now: () => DateTime(2026, 12, 30, 12),
      );

      final nextMonth1 = await repo.getUpcomingMovies(UpcomingWindow.nextMonth);
      final nextMonth2 = await repo.getUpcomingMovies(UpcomingWindow.nextMonth);
      final nextWeek = await repo.getUpcomingMovies(UpcomingWindow.nextWeek);

      expect(nextMonth1.single.genreIds, [878, 28]);
      expect(nextMonth2, hasLength(1));
      expect(nextWeek, hasLength(1));

      // Only 2 network calls (second nextMonth hit cache; nextWeek used separate cache key).
      expect(requestedParams, hasLength(2));
      expect(requestedParams[0]['primary_release_date.gte'], '2027-01-01');
      expect(requestedParams[0]['primary_release_date.lte'], '2027-01-31');
      expect(requestedParams[1]['primary_release_date.gte'], '2026-12-31');
      expect(requestedParams[1]['primary_release_date.lte'], '2027-01-06');
    });
  });
}
