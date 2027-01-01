import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/models/media_models.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/features/discover/presentation/widgets/poster_card.dart';

void main() {
  final sample = MediaSummary(
    source: MediaSource.tmdb,
    externalId: '46896',
    mediaType: MediaType.tv,
    title: 'The Originals',
    overview: 'Vampire drama',
    posterPath: null,
    backdropPath: null,
    releaseDate: DateTime(2013, 10, 3),
    voteAverage: 8.6,
    voteCount: 4000,
    genreIds: const [18],
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    bool isTracked = false,
    bool isFavorite = false,
    ShowStatus? trackedStatus,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              height: 248,
              child: PosterCard(
                item: sample,
                width: 128,
                isTracked: isTracked,
                isFavorite: isFavorite,
                trackedStatus: trackedStatus,
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows both favorite heart and Watched badge together',
      (tester) async {
    await pumpCard(
      tester,
      isTracked: true,
      isFavorite: true,
      trackedStatus: ShowStatus.completed,
    );

    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.text('Watched'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('renders distinct status badges for Watching, Wishlist, On Hold, and Dropped',
      (tester) async {
    for (final entry in <(ShowStatus, String, IconData)>[
      (ShowStatus.watching, 'Watching', Icons.play_arrow_rounded),
      (ShowStatus.wishlist, 'Wishlist', Icons.bookmark_rounded),
      (ShowStatus.onHold, 'On Hold', Icons.pause_rounded),
      (ShowStatus.dropped, 'Dropped', Icons.close_rounded),
    ]) {
      await pumpCard(
        tester,
        isTracked: true,
        isFavorite: false,
        trackedStatus: entry.$1,
      );

      expect(find.byIcon(Icons.favorite_rounded), findsNothing);
      expect(find.text(entry.$2), findsOneWidget);
      expect(find.byIcon(entry.$3), findsOneWidget);
    }
  });
}
