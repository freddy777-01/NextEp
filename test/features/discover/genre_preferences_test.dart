import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/models/media_genres.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/features/discover/data/genre_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MediaGenres.resolveTopGenres', () {
    test('maps explicit genres cleanly across Movie and TV TMDB IDs', () {
      final movieRes = MediaGenres.resolveTopGenres(
        mediaType: MediaType.movie,
        explicitKeys: const {'action', 'scifi'},
        libraryEntries: const [],
      );
      expect(movieRes.tmdbIds, containsAll([28, 878]));
      expect(movieRes.labels, containsAll(['Action', 'Sci-Fi']));

      final tvRes = MediaGenres.resolveTopGenres(
        mediaType: MediaType.tv,
        explicitKeys: const {'action', 'scifi'},
        libraryEntries: const [],
      );
      // Movie Action->10759, Movie Sci-Fi->10765 on TMDB TV.
      expect(tvRes.tmdbIds, containsAll([10759, 10765]));
    });

    test('learns genres from Watch List and weights Favorites higher', () {
      final res = MediaGenres.resolveTopGenres(
        mediaType: MediaType.movie,
        explicitKeys: const {},
        libraryEntries: const [
          (mediaType: MediaType.movie, isFavorite: true, genreIds: '878,53'),
          (mediaType: MediaType.movie, isFavorite: false, genreIds: '35'),
        ],
        maxKeys: 2,
      );
      expect(res.labels, containsAll(['Sci-Fi', 'Thriller']));
      expect(res.labels, isNot(contains('Comedy')));
    });
  });

  group('GenrePreferencesController', () {
    test('persists selected genres and prompt dismissal in SharedPreferences',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final c1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c1.dispose);

      await c1
          .read(genrePreferencesProvider.notifier)
          .setFavoriteGenres({'scifi', 'mystery'});

      final c2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c2.dispose);

      final loaded = c2.read(genrePreferencesProvider);
      expect(loaded.favoriteGenreKeys, {'scifi', 'mystery'});
      expect(loaded.promptDismissed, isTrue);
    });
  });
}
