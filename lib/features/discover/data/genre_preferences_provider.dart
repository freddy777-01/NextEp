import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/metadata/models/media_genres.dart';
import '../../../core/preferences/preferences_provider.dart';

/// Persisted user genre preferences for local-first Explore personalization.
class GenrePreferencesState {
  const GenrePreferencesState({
    this.favoriteGenreKeys = const {},
    this.promptDismissed = false,
  });

  final Set<String> favoriteGenreKeys;
  final bool promptDismissed;

  bool get hasExplicitGenres => favoriteGenreKeys.isNotEmpty;

  GenrePreferencesState copyWith({
    Set<String>? favoriteGenreKeys,
    bool? promptDismissed,
  }) {
    return GenrePreferencesState(
      favoriteGenreKeys: favoriteGenreKeys ?? this.favoriteGenreKeys,
      promptDismissed: promptDismissed ?? this.promptDismissed,
    );
  }
}

class GenrePreferencesController extends Notifier<GenrePreferencesState> {
  static const String genresStorageKey = 'nextep_favorite_genres';
  static const String dismissedStorageKey = 'nextep_genre_prompt_dismissed';

  @override
  GenrePreferencesState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final saved = prefs.getStringList(genresStorageKey) ?? const <String>[];
    final valid = saved.where((k) => MediaGenres.byKey(k) != null).toSet();
    final dismissed = prefs.getBool(dismissedStorageKey) ?? false;
    return GenrePreferencesState(
      favoriteGenreKeys: valid,
      promptDismissed: dismissed,
    );
  }

  Future<void> setFavoriteGenres(Set<String> keys) async {
    final valid = keys.where((k) => MediaGenres.byKey(k) != null).toSet();
    state = state.copyWith(
      favoriteGenreKeys: valid,
      promptDismissed: valid.isNotEmpty ? true : state.promptDismissed,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(genresStorageKey, valid.toList()..sort());
    if (valid.isNotEmpty) {
      await prefs.setBool(dismissedStorageKey, true);
    }
  }

  Future<void> toggleGenre(String key) async {
    if (MediaGenres.byKey(key) == null) return;
    final next = {...state.favoriteGenreKeys};
    if (!next.add(key)) {
      next.remove(key);
    }
    await setFavoriteGenres(next);
  }

  Future<void> dismissPrompt() async {
    if (state.promptDismissed) return;
    state = state.copyWith(promptDismissed: true);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(dismissedStorageKey, true);
  }
}

final genrePreferencesProvider =
    NotifierProvider<GenrePreferencesController, GenrePreferencesState>(
  GenrePreferencesController.new,
);

/// Resolved personalized TMDB genre profile for either Movies or TV Shows,
/// combining explicit genre selections with genres learned from the local Watch List.
typedef ResolvedTasteProfile = ({
  List<int> tmdbIds,
  List<String> labels,
  String cacheKey,
});

final resolvedTasteProfileProvider =
    Provider.family<ResolvedTasteProfile, MediaType>((ref, mediaType) {
  final genrePrefs = ref.watch(genrePreferencesProvider);
  final shows = ref.watch(libraryShowsProvider).value ?? const <Show>[];

  final libraryEntries = shows
      .map(
        (s) => (
          mediaType: s.mediaType,
          isFavorite: s.isFavorite,
          genreIds: s.genreIds,
        ),
      )
      .toList();

  final resolved = MediaGenres.resolveTopGenres(
    mediaType: mediaType,
    explicitKeys: genrePrefs.favoriteGenreKeys,
    libraryEntries: libraryEntries,
  );

  final sorted = [...resolved.tmdbIds]..sort();
  return (
    tmdbIds: sorted,
    labels: resolved.labels,
    cacheKey: sorted.join(','),
  );
});
