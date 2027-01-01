import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/metadata_providers.dart';
import 'package:nextep/core/metadata/models/media_models.dart';
import 'package:nextep/features/discover/presentation/media_detail_screen.dart';

MediaDetail _tvDetail({
  String statusText = 'Returning Series',
  DateTime? firstAirDate,
  EpisodeSummary? nextEpisodeToAir,
  List<SeasonSummary> seasons = const [],
}) {
  return MediaDetail(
    summary: MediaSummary(
      source: MediaSource.tmdb,
      externalId: '124364',
      mediaType: MediaType.tv,
      title: 'FROM',
      overview: 'A mysterious town traps everyone who enters.',
      releaseDate: firstAirDate ?? DateTime(2022, 2, 20),
    ),
    statusText: statusText,
    nextEpisodeToAir: nextEpisodeToAir,
    seasons: seasons,
  );
}

void main() {
  final fixedNow = DateTime(2027, 1, 1);

  group('resolveTvNextReleaseSummary', () {
    test('prefers nextEpisodeToAir with exact date and countdown', () {
      final detail = _tvDetail(
        nextEpisodeToAir: EpisodeSummary(
          seasonNumber: 2,
          episodeNumber: 5,
          title: 'The Cabin',
          airDate: DateTime(2027, 1, 15),
        ),
      );

      final result = resolveTvNextReleaseSummary(detail, now: fixedNow);
      expect(result, isNotNull);
      expect(result!.title, 'Next Episode • S02E05');
      expect(result.subtitle, contains('The Cabin'));
      expect(result.subtitle, contains('Jan 15'));
      expect(result.subtitle, contains('In 2w'));
      expect(result.hasExactDate, isTrue);
    });

    test('handles nextEpisodeToAir without air date', () {
      final detail = _tvDetail(
        nextEpisodeToAir: const EpisodeSummary(
          seasonNumber: 5,
          episodeNumber: 1,
          title: 'Episode 1',
        ),
      );

      final result = resolveTvNextReleaseSummary(detail, now: fixedNow);
      expect(result, isNotNull);
      expect(result!.title, 'Next Episode • S05E01');
      expect(result.subtitle, 'Air date TBA');
      expect(result.hasExactDate, isFalse);
    });

    test('falls back to dated upcoming season when nextEpisodeToAir is null',
        () {
      final detail = _tvDetail(
        seasons: [
          SeasonSummary(
            seasonNumber: 1,
            name: 'Season 1',
            airDate: DateTime(2022, 2, 20),
            episodeCount: 10,
          ),
          SeasonSummary(
            seasonNumber: 5,
            name: 'Season 5',
            airDate: DateTime(2027, 3, 10),
            episodeCount: 10,
          ),
        ],
      );

      final result = resolveTvNextReleaseSummary(detail, now: fixedNow);
      expect(result, isNotNull);
      expect(result!.title, 'Next Season • Season 5');
      expect(result.subtitle, contains('Mar 10'));
      expect(result.hasExactDate, isTrue);
    });

    test('handles unannounced 0-episode null-date future season (FROM S5)', () {
      final detail = _tvDetail(
        seasons: [
          SeasonSummary(
            seasonNumber: 1,
            name: 'Season 1',
            airDate: DateTime(2022, 2, 20),
            episodeCount: 10,
          ),
          const SeasonSummary(
            seasonNumber: 5,
            name: 'Season 5',
            airDate: null,
            episodeCount: 0,
          ),
        ],
      );

      final result = resolveTvNextReleaseSummary(detail, now: fixedNow);
      expect(result, isNotNull);
      expect(result!.title, 'Season 5 • Upcoming');
      expect(result.subtitle, 'Release date TBA');
      expect(result.hasExactDate, isFalse);
    });

    test('falls back to Returning Series TBA when no future season exists', () {
      final detail = _tvDetail(
        seasons: [
          SeasonSummary(
            seasonNumber: 1,
            name: 'Season 1',
            airDate: DateTime(2022, 2, 20),
            episodeCount: 10,
          ),
        ],
      );

      final result = resolveTvNextReleaseSummary(detail, now: fixedNow);
      expect(result, isNotNull);
      expect(result!.title, 'Returning Series');
      expect(result.subtitle, 'Next season release date TBA');
      expect(result.hasExactDate, isFalse);
    });

    test('returns null for ended series and movies', () {
      final endedTv = _tvDetail(statusText: 'Ended');
      expect(resolveTvNextReleaseSummary(endedTv, now: fixedNow), isNull);

      final movie = MediaDetail(
        summary: MediaSummary(
          source: MediaSource.tmdb,
          externalId: '101',
          mediaType: MediaType.movie,
          title: 'Inception',
          releaseDate: DateTime(2010, 7, 16),
        ),
        statusText: 'Released',
      );
      expect(resolveTvNextReleaseSummary(movie, now: fixedNow), isNull);
    });
  });

  group('MediaDetailScreen TV upcoming polish', () {
    testWidgets(
      'renders unannounced 0-episode season as Upcoming TBA with schedule icon and no checkbox',
      (tester) async {
        final detail = _tvDetail(
          seasons: [
            SeasonSummary(
              seasonNumber: 1,
              name: 'Season 1',
              airDate: DateTime(2022, 2, 20),
              episodeCount: 10,
            ),
            const SeasonSummary(
              seasonNumber: 5,
              name: 'Season 5',
              airDate: null,
              episodeCount: 0,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              mediaDetailProvider(
                (mediaType: MediaType.tv, externalId: '124364'),
              ).overrideWith((ref) async => detail),
              trackedShowProvider(
                (source: MediaSource.tmdb, externalId: '124364'),
              ).overrideWith((ref) => Stream.value(null)),
              libraryShowsProvider.overrideWith((ref) => Stream.value(const [])),
            ],
            child: const MaterialApp(
              home: MediaDetailScreen(
                mediaType: MediaType.tv,
                externalId: '124364',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Top-of-page summary strip
        expect(find.text('Season 5 • Upcoming'), findsOneWidget);
        expect(find.text('Release date TBA'), findsOneWidget);

        // Scroll down to Seasons section
        await tester.scrollUntilVisible(
          find.text('Upcoming • Release date TBA'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Upcoming • Release date TBA'), findsOneWidget);
        expect(find.text('0 episodes'), findsNothing);
        // Only Season 1 gets a checkbox; Season 5 uses schedule icon instead.
        expect(find.byType(Checkbox), findsOneWidget);
        expect(find.byIcon(Icons.schedule_rounded), findsAtLeastNWidgets(1));

        // Expanding unannounced Season 5 shows friendly message without network fetch.
        await tester.tap(find.text('Season 5'));
        await tester.pumpAndSettle();
        expect(
          find.text('Episodes haven\'t been announced yet.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders top-of-page Next Episode strip when nextEpisodeToAir is present',
      (tester) async {
        final detail = _tvDetail(
          nextEpisodeToAir: EpisodeSummary(
            seasonNumber: 2,
            episodeNumber: 5,
            title: 'The Cabin',
            airDate: DateTime.now().add(const Duration(days: 5)),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              mediaDetailProvider(
                (mediaType: MediaType.tv, externalId: '124364'),
              ).overrideWith((ref) async => detail),
              trackedShowProvider(
                (source: MediaSource.tmdb, externalId: '124364'),
              ).overrideWith((ref) => Stream.value(null)),
              libraryShowsProvider.overrideWith((ref) => Stream.value(const [])),
            ],
            child: const MaterialApp(
              home: MediaDetailScreen(
                mediaType: MediaType.tv,
                externalId: '124364',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Next Episode • S02E05'), findsOneWidget);
        expect(find.byIcon(Icons.upcoming_rounded), findsOneWidget);
      },
    );
  });
}
