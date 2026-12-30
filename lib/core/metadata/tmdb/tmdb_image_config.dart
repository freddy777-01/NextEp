/// Builds TMDB CDN image URLs from relative paths returned by the TMDB API.
abstract final class TmdbImageConfig {
  static const String _baseUrl = 'https://image.tmdb.org/t/p';

  static String? posterUrl(String? path, {String size = 'w342'}) {
    return _build(path, size);
  }

  static String? backdropUrl(String? path, {String size = 'w780'}) {
    return _build(path, size);
  }

  static String? stillUrl(String? path, {String size = 'w300'}) {
    return _build(path, size);
  }

  static String? profileUrl(String? path, {String size = 'w185'}) {
    return _build(path, size);
  }

  static String youtubeThumbnailUrl(String videoKey) {
    return 'https://img.youtube.com/vi/$videoKey/hqdefault.jpg';
  }

  static String youtubeWatchUrl(String videoKey) {
    return 'https://www.youtube.com/watch?v=$videoKey';
  }

  static String? _build(String? path, String size) {
    if (path == null || path.trim().isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final normalized = path.startsWith('/') ? path : '/$path';
    return '$_baseUrl/$size$normalized';
  }
}
