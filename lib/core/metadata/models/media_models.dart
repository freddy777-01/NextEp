import '../../database/tables/shows_table.dart';

/// Normalized lightweight representation of a movie or TV show from a metadata provider.
class MediaSummary {
  const MediaSummary({
    required this.source,
    required this.externalId,
    required this.mediaType,
    required this.title,
    this.overview = '',
    this.posterPath,
    this.backdropPath,
    this.releaseDate,
    this.voteAverage,
    this.voteCount = 0,
    this.genreIds = const [],
  });

  final MediaSource source;
  final String externalId;
  final MediaType mediaType;
  final String title;
  final String overview;
  final String? posterPath;
  final String? backdropPath;
  final DateTime? releaseDate;
  final double? voteAverage;
  final int voteCount;
  final List<int> genreIds;

  String get key => '${source.storageKey}:${mediaType.storageKey}:$externalId';

  int? get releaseYear => releaseDate?.year;

  Map<String, dynamic> toJson() => {
        'source': source.storageKey,
        'externalId': externalId,
        'mediaType': mediaType.storageKey,
        'title': title,
        'overview': overview,
        'posterPath': posterPath,
        'backdropPath': backdropPath,
        'releaseDate': releaseDate?.toIso8601String(),
        'voteAverage': voteAverage,
        'voteCount': voteCount,
        'genreIds': genreIds,
      };

  factory MediaSummary.fromJson(Map<String, dynamic> json) {
    return MediaSummary(
      source: MediaSource.fromStorageKey(json['source'] as String? ?? 'tmdb'),
      externalId: json['externalId'] as String? ?? '',
      mediaType: MediaType.fromStorageKey(json['mediaType'] as String? ?? 'tv'),
      title: json['title'] as String? ?? 'Untitled',
      overview: json['overview'] as String? ?? '',
      posterPath: json['posterPath'] as String?,
      backdropPath: json['backdropPath'] as String?,
      releaseDate: _tryParseDate(json['releaseDate'] as String?),
      voteAverage: (json['voteAverage'] as num?)?.toDouble(),
      voteCount: (json['voteCount'] as num?)?.toInt() ?? 0,
      genreIds: (json['genreIds'] as List<dynamic>? ?? const [])
          .whereType<num>()
          .map((e) => e.toInt())
          .toList(),
    );
  }
}

/// Normalized summary of a TV season.
class SeasonSummary {
  const SeasonSummary({
    required this.seasonNumber,
    required this.name,
    this.overview = '',
    this.posterPath,
    this.airDate,
    this.episodeCount = 0,
  });

  final int seasonNumber;
  final String name;
  final String overview;
  final String? posterPath;
  final DateTime? airDate;
  final int episodeCount;

  Map<String, dynamic> toJson() => {
        'seasonNumber': seasonNumber,
        'name': name,
        'overview': overview,
        'posterPath': posterPath,
        'airDate': airDate?.toIso8601String(),
        'episodeCount': episodeCount,
      };

  factory SeasonSummary.fromJson(Map<String, dynamic> json) {
    return SeasonSummary(
      seasonNumber: (json['seasonNumber'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      overview: json['overview'] as String? ?? '',
      posterPath: json['posterPath'] as String?,
      airDate: _tryParseDate(json['airDate'] as String?),
      episodeCount: (json['episodeCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Normalized summary of a TV episode.
class EpisodeSummary {
  const EpisodeSummary({
    required this.seasonNumber,
    required this.episodeNumber,
    required this.title,
    this.overview = '',
    this.airDate,
    this.stillPath,
    this.runtimeMinutes,
  });

  final int seasonNumber;
  final int episodeNumber;
  final String title;
  final String overview;
  final DateTime? airDate;
  final String? stillPath;
  final int? runtimeMinutes;

  Map<String, dynamic> toJson() => {
        'seasonNumber': seasonNumber,
        'episodeNumber': episodeNumber,
        'title': title,
        'overview': overview,
        'airDate': airDate?.toIso8601String(),
        'stillPath': stillPath,
        'runtimeMinutes': runtimeMinutes,
      };

  factory EpisodeSummary.fromJson(Map<String, dynamic> json) {
    return EpisodeSummary(
      seasonNumber: (json['seasonNumber'] as num?)?.toInt() ?? 0,
      episodeNumber: (json['episodeNumber'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      overview: json['overview'] as String? ?? '',
      airDate: _tryParseDate(json['airDate'] as String?),
      stillPath: json['stillPath'] as String?,
      runtimeMinutes: (json['runtimeMinutes'] as num?)?.toInt(),
    );
  }
}

/// Normalized cast member (actor) for a movie or TV show.
class CastMember {
  const CastMember({
    required this.id,
    required this.name,
    this.character = '',
    this.profilePath,
  });

  final String id;
  final String name;
  final String character;
  final String? profilePath;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'character': character,
        'profilePath': profilePath,
      };

  factory CastMember.fromJson(Map<String, dynamic> json) {
    return CastMember(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      character: json['character'] as String? ?? '',
      profilePath: json['profilePath'] as String?,
    );
  }
}

/// Normalized trailer or video clip hosted on YouTube.
class MediaVideo {
  const MediaVideo({
    required this.key,
    required this.name,
    required this.type,
    this.site = 'YouTube',
    this.official = false,
  });

  final String key;
  final String name;
  final String type;
  final String site;
  final bool official;

  bool get isYouTube => site.toLowerCase() == 'youtube';

  Map<String, dynamic> toJson() => {
        'key': key,
        'name': name,
        'type': type,
        'site': site,
        'official': official,
      };

  factory MediaVideo.fromJson(Map<String, dynamic> json) {
    return MediaVideo(
      key: json['key'] as String? ?? '',
      name: json['name'] as String? ?? '',
      type: json['type'] as String? ?? 'Video',
      site: json['site'] as String? ?? 'YouTube',
      official: json['official'] as bool? ?? false,
    );
  }
}

/// Detailed view of a movie or TV show, including genres, runtime, cast, trailers,
/// countries, studios, recommendations, and TV seasons.
class MediaDetail {
  const MediaDetail({
    required this.summary,
    this.genres = const [],
    this.runtimeMinutes,
    this.statusText,
    this.tagline,
    this.numberOfSeasons,
    this.numberOfEpisodes,
    this.nextEpisodeToAir,
    this.seasons = const [],
    this.originCountries = const [],
    this.spokenLanguages = const [],
    this.productionCompanies = const [],
    this.creatorsOrDirectors = const [],
    this.cast = const [],
    this.videos = const [],
    this.recommendations = const [],
  });

  final MediaSummary summary;
  final List<String> genres;
  final int? runtimeMinutes;
  final String? statusText;
  final String? tagline;
  final int? numberOfSeasons;
  final int? numberOfEpisodes;
  final EpisodeSummary? nextEpisodeToAir;
  final List<SeasonSummary> seasons;
  final List<String> originCountries;
  final List<String> spokenLanguages;
  final List<String> productionCompanies;
  final List<String> creatorsOrDirectors;
  final List<CastMember> cast;
  final List<MediaVideo> videos;
  final List<MediaSummary> recommendations;

  MediaVideo? get primaryTrailer {
    if (videos.isEmpty) return null;
    return videos.first;
  }

  Map<String, dynamic> toJson() => {
        'summary': summary.toJson(),
        'genres': genres,
        'runtimeMinutes': runtimeMinutes,
        'statusText': statusText,
        'tagline': tagline,
        'numberOfSeasons': numberOfSeasons,
        'numberOfEpisodes': numberOfEpisodes,
        'nextEpisodeToAir': nextEpisodeToAir?.toJson(),
        'seasons': seasons.map((s) => s.toJson()).toList(),
        'originCountries': originCountries,
        'spokenLanguages': spokenLanguages,
        'productionCompanies': productionCompanies,
        'creatorsOrDirectors': creatorsOrDirectors,
        'cast': cast.map((c) => c.toJson()).toList(),
        'videos': videos.map((v) => v.toJson()).toList(),
        'recommendations': recommendations.map((r) => r.toJson()).toList(),
      };

  factory MediaDetail.fromJson(Map<String, dynamic> json) {
    final rawSeasons = (json['seasons'] as List<dynamic>? ?? const []);
    final rawCast = (json['cast'] as List<dynamic>? ?? const []);
    final rawVideos = (json['videos'] as List<dynamic>? ?? const []);
    final rawRecs = (json['recommendations'] as List<dynamic>? ?? const []);
    final rawNextEpisode = json['nextEpisodeToAir'];
    return MediaDetail(
      summary: MediaSummary.fromJson(
        Map<String, dynamic>.from(json['summary'] as Map? ?? const {}),
      ),
      genres: (json['genres'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      runtimeMinutes: (json['runtimeMinutes'] as num?)?.toInt(),
      statusText: json['statusText'] as String?,
      tagline: json['tagline'] as String?,
      numberOfSeasons: (json['numberOfSeasons'] as num?)?.toInt(),
      numberOfEpisodes: (json['numberOfEpisodes'] as num?)?.toInt(),
      nextEpisodeToAir: rawNextEpisode is Map
          ? EpisodeSummary.fromJson(Map<String, dynamic>.from(rawNextEpisode))
          : null,
      seasons: rawSeasons
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => SeasonSummary.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      originCountries: (json['originCountries'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      spokenLanguages: (json['spokenLanguages'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      productionCompanies:
          (json['productionCompanies'] as List<dynamic>? ?? const [])
              .whereType<String>()
              .toList(),
      creatorsOrDirectors:
          (json['creatorsOrDirectors'] as List<dynamic>? ?? const [])
              .whereType<String>()
              .toList(),
      cast: rawCast
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => CastMember.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      videos: rawVideos
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => MediaVideo.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      recommendations: rawRecs
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => MediaSummary.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }
}

/// Discovery feed categories backed by TMDB and locally cached in Drift.
enum CatalogFeedType {
  trendingMovies('trending_movies', 'Trending Movies'),
  upcomingMovies('upcoming_movies_v2', 'Upcoming Movies'),
  popularMovies('popular_movies', 'Popular Movies'),
  topRatedMovies('top_rated_movies', 'Top Rated Movies'),
  trendingTv('trending_tv', 'Trending TV'),
  onTheAirTv('on_the_air_tv', 'On The Air'),
  popularTv('popular_tv', 'Popular TV');

  const CatalogFeedType(this.cacheKey, this.label);

  final String cacheKey;
  final String label;

  static CatalogFeedType fromCacheKey(String key) {
    return CatalogFeedType.values.firstWhere(
      (value) => value.cacheKey == key,
      orElse: () => CatalogFeedType.trendingMovies,
    );
  }
}

/// Timeframe windows for filtering upcoming movie releases on TMDB.
enum UpcomingWindow {
  all('all', 'All Upcoming'),
  nextWeek('next_week', 'Next 7 Days'),
  thisMonth('this_month', 'This Month'),
  nextMonth('next_month', 'Next Month'),
  next2Months('next_2_months', 'Next 2 Months');

  const UpcomingWindow(this.storageKey, this.label);

  final String storageKey;
  final String label;

  /// Computes inclusive `[start, end]` calendar-day bounds relative to [now].
  ({DateTime start, DateTime? end}) dateRange(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    return switch (this) {
      UpcomingWindow.all => (start: tomorrow, end: null),
      UpcomingWindow.nextWeek => (
          start: tomorrow,
          end: today.add(const Duration(days: 7)),
        ),
      UpcomingWindow.thisMonth => () {
          final lastDayOfMonth = DateTime(today.year, today.month + 1, 0);
          // If today is already the last day of the month, return today..today
          // so the range stays valid instead of inverting.
          final effectiveStart =
              tomorrow.isAfter(lastDayOfMonth) ? lastDayOfMonth : tomorrow;
          return (start: effectiveStart, end: lastDayOfMonth);
        }(),
      UpcomingWindow.nextMonth => (
          start: DateTime(today.year, today.month + 1, 1),
          end: DateTime(today.year, today.month + 2, 0),
        ),
      UpcomingWindow.next2Months => (
          start: tomorrow,
          end: DateTime(today.year, today.month + 3, 0),
        ),
    };
  }

  static String formatIsoDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static UpcomingWindow fromStorageKey(String? key) {
    if (key == null || key.isEmpty) return UpcomingWindow.all;
    return UpcomingWindow.values.firstWhere(
      (w) => w.storageKey == key,
      orElse: () => UpcomingWindow.all,
    );
  }
}

/// Typed exception thrown by metadata API clients and repositories.
class MetadataException implements Exception {
  const MetadataException(
    this.message, {
    this.statusCode,
    this.isMissingCredentials = false,
    this.isRateLimited = false,
  });

  final String message;
  final int? statusCode;
  final bool isMissingCredentials;
  final bool isRateLimited;

  @override
  String toString() => 'MetadataException($message)';
}

DateTime? _tryParseDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  return DateTime.tryParse(raw.trim());
}

const Set<String> _preReleaseStatuses = {
  'rumored',
  'planned',
  'in production',
  'post production',
  'upcoming',
};

/// Returns true if an episode or season [airDate] is strictly after today (unaired).
bool isAirDateUnreleased(DateTime? airDate, {DateTime? now}) {
  if (airDate == null) return false;
  final current = now ?? DateTime.now();
  final todayEnd = DateTime(current.year, current.month, current.day, 23, 59, 59);
  return airDate.toLocal().isAfter(todayEnd);
}

/// Returns true if a movie or TV series has not released/premiered yet and
/// therefore must not be marked as watched or completed.
bool isMediaDetailUnreleased(MediaDetail detail, {DateTime? now}) {
  final current = now ?? DateTime.now();
  if (isAirDateUnreleased(detail.summary.releaseDate, now: current)) {
    return true;
  }

  final status = detail.statusText?.trim().toLowerCase();
  if (status != null && _preReleaseStatuses.contains(status)) {
    return true;
  }

  // For TV shows without a top-level premiere date, check if all regular seasons are unaired.
  if (detail.summary.mediaType == MediaType.tv &&
      detail.summary.releaseDate == null) {
    final regularSeasons =
        detail.seasons.where((s) => s.seasonNumber > 0).toList();
    if (regularSeasons.isNotEmpty &&
        regularSeasons.every(
          (s) => s.airDate != null && isAirDateUnreleased(s.airDate, now: current),
        )) {
      return true;
    }
  }

  return false;
}
