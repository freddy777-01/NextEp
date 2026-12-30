import '../../database/tables/shows_table.dart';

/// Canonical unified genre item that maps seamlessly to both TMDB Movie and TV genre IDs.
class MediaGenre {
  const MediaGenre({
    required this.key,
    required this.label,
    required this.movieIds,
    required this.tvIds,
  });

  final String key;
  final String label;
  final List<int> movieIds;
  final List<int> tvIds;

  List<int> tmdbIdsFor(MediaType mediaType) =>
      mediaType == MediaType.movie ? movieIds : tvIds;
}

/// Curated TMDB genre catalog supporting both Movies and TV Shows without network lookups.
abstract final class MediaGenres {
  static const List<MediaGenre> all = [
    MediaGenre(
      key: 'action',
      label: 'Action',
      movieIds: [28],
      tvIds: [10759],
    ),
    MediaGenre(
      key: 'adventure',
      label: 'Adventure',
      movieIds: [12],
      tvIds: [10759],
    ),
    MediaGenre(
      key: 'animation',
      label: 'Animation',
      movieIds: [16],
      tvIds: [16],
    ),
    MediaGenre(
      key: 'comedy',
      label: 'Comedy',
      movieIds: [35],
      tvIds: [35],
    ),
    MediaGenre(
      key: 'crime',
      label: 'Crime',
      movieIds: [80],
      tvIds: [80],
    ),
    MediaGenre(
      key: 'documentary',
      label: 'Documentary',
      movieIds: [99],
      tvIds: [99],
    ),
    MediaGenre(
      key: 'drama',
      label: 'Drama',
      movieIds: [18],
      tvIds: [18],
    ),
    MediaGenre(
      key: 'family',
      label: 'Family',
      movieIds: [10751],
      tvIds: [10751],
    ),
    MediaGenre(
      key: 'fantasy',
      label: 'Fantasy',
      movieIds: [14],
      tvIds: [10765],
    ),
    MediaGenre(
      key: 'horror',
      label: 'Horror',
      movieIds: [27],
      tvIds: [9648, 10765],
    ),
    MediaGenre(
      key: 'mystery',
      label: 'Mystery',
      movieIds: [9648],
      tvIds: [9648],
    ),
    MediaGenre(
      key: 'romance',
      label: 'Romance',
      movieIds: [10749],
      tvIds: [10749, 18],
    ),
    MediaGenre(
      key: 'scifi',
      label: 'Sci-Fi',
      movieIds: [878],
      tvIds: [10765],
    ),
    MediaGenre(
      key: 'thriller',
      label: 'Thriller',
      movieIds: [53],
      tvIds: [80, 9648],
    ),
  ];

  static MediaGenre? byKey(String key) {
    for (final genre in all) {
      if (genre.key == key) return genre;
    }
    return null;
  }

  /// Maps a stored TMDB numeric genre ID back to matching canonical keys.
  static List<String> keysForTmdbId(int tmdbId, MediaType mediaType) {
    final matches = <String>[];
    for (final genre in all) {
      if (genre.tmdbIdsFor(mediaType).contains(tmdbId)) {
        matches.add(genre.key);
      }
    }
    return matches;
  }

  /// Parses comma-separated TMDB genre IDs stored in Drift's `shows.genre_ids`.
  static List<int> parseStoredIds(String raw) {
    if (raw.trim().isEmpty) return const [];
    final result = <int>[];
    for (final part in raw.split(',')) {
      final parsed = int.tryParse(part.trim());
      if (parsed != null && parsed > 0) {
        result.add(parsed);
      }
    }
    return result;
  }

  /// Encodes TMDB genre IDs as a compact comma-separated string for Drift storage.
  static String encodeIds(List<int> ids) {
    if (ids.isEmpty) return '';
    return ids.toSet().join(',');
  }

  /// Resolves a prioritized list of unique TMDB genre IDs for [mediaType]
  /// by blending explicit favorite genre keys with tracked Watch List/Favorites.
  static ({List<int> tmdbIds, List<String> labels}) resolveTopGenres({
    required MediaType mediaType,
    required Set<String> explicitKeys,
    required List<({MediaType mediaType, bool isFavorite, String genreIds})>
        libraryEntries,
    int maxKeys = 3,
  }) {
    final scores = <String, int>{};

    // Explicit user selections carry the strongest weight.
    for (final key in explicitKeys) {
      if (byKey(key) != null) {
        scores[key] = (scores[key] ?? 0) + 10;
      }
    }

    // Implicit learning from user's local library (Favorites weighted 3x).
    for (final entry in libraryEntries) {
      final ids = parseStoredIds(entry.genreIds);
      if (ids.isEmpty) continue;
      final weight = entry.isFavorite ? 3 : 1;
      final seenForShow = <String>{};
      for (final id in ids) {
        for (final key in keysForTmdbId(id, entry.mediaType)) {
          if (seenForShow.add(key)) {
            scores[key] = (scores[key] ?? 0) + weight;
          }
        }
      }
    }

    if (scores.isEmpty) {
      return (tmdbIds: const [], labels: const []);
    }

    final ranked = scores.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        return a.key.compareTo(b.key);
      });

    final chosenGenres = ranked
        .take(maxKeys)
        .map((e) => byKey(e.key))
        .whereType<MediaGenre>()
        .toList();

    final tmdbIds = <int>{};
    final labels = <String>[];
    for (final genre in chosenGenres) {
      labels.add(genre.label);
      tmdbIds.addAll(genre.tmdbIdsFor(mediaType));
    }

    return (tmdbIds: tmdbIds.toList(), labels: labels);
  }
}
