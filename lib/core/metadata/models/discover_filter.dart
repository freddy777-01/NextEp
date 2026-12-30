import '../../database/tables/shows_table.dart';
import 'media_genres.dart';

enum DiscoverSortOption {
  popular('Most Popular'),
  topRated('Highest Rated'),
  newest('Newest'),
  mostVoted('Most Voted');

  const DiscoverSortOption(this.label);
  final String label;

  String tmdbSortBy(MediaType mediaType) {
    return switch (this) {
      DiscoverSortOption.popular => 'popularity.desc',
      DiscoverSortOption.topRated => 'vote_average.desc',
      DiscoverSortOption.newest => mediaType == MediaType.movie
          ? 'primary_release_date.desc'
          : 'first_air_date.desc',
      DiscoverSortOption.mostVoted => 'vote_count.desc',
    };
  }
}

enum ReleaseEra {
  any('Any'),
  thisYear('This Year'),
  twenties('2020s'),
  tens('2010s'),
  classic('Classic'),
  customYear('Year'),
  yearRange('Range');

  const ReleaseEra(this.label);
  final String label;
}

enum MovieRuntimeFilter {
  any('Any'),
  short('< 90m'),
  standard('90–130m'),
  epic('130m+');

  const MovieRuntimeFilter(this.label);
  final String label;
}

enum TvSeriesStatusFilter {
  any('Any'),
  ended('Ended / Complete'),
  returning('Ongoing'),
  miniseries('Miniseries');

  const TvSeriesStatusFilter(this.label);
  final String label;
}

/// Curated languages for quick international discovery on TMDB.
class DiscoverLanguage {
  const DiscoverLanguage(this.code, this.label);

  final String code;
  final String label;

  static const List<DiscoverLanguage> common = [
    DiscoverLanguage('en', 'English'),
    DiscoverLanguage('ko', 'Korean'),
    DiscoverLanguage('ja', 'Japanese'),
    DiscoverLanguage('es', 'Spanish'),
    DiscoverLanguage('tr', 'Turkish'),
    DiscoverLanguage('hi', 'Hindi'),
    DiscoverLanguage('fr', 'French'),
  ];

  static String? labelFor(String? code) {
    if (code == null) return null;
    for (final lang in common) {
      if (lang.code == code) return lang.label;
    }
    return code.toUpperCase();
  }
}

/// Clean immutable filter state for Explore's TMDB `/discover` sheet and grid.
class DiscoverFilter {
  const DiscoverFilter({
    this.mediaType = MediaType.movie,
    this.sortBy = DiscoverSortOption.popular,
    this.genreKeys = const {},
    this.minRating,
    this.releaseEra = ReleaseEra.any,
    this.customYear,
    this.startYear,
    this.endYear,
    this.languageCode,
    this.movieRuntime = MovieRuntimeFilter.any,
    this.tvSeriesStatus = TvSeriesStatusFilter.any,
    this.hideTracked = false,
    this.applied = false,
  });

  final MediaType mediaType;
  final DiscoverSortOption sortBy;
  final Set<String> genreKeys;
  final double? minRating;
  final ReleaseEra releaseEra;
  final int? customYear;
  final int? startYear;
  final int? endYear;
  final String? languageCode;
  final MovieRuntimeFilter movieRuntime;
  final TvSeriesStatusFilter tvSeriesStatus;
  final bool hideTracked;

  /// True once the user explicitly applies filters in Explore.
  final bool applied;

  bool get hasAnyCriteria =>
      sortBy != DiscoverSortOption.popular ||
      genreKeys.isNotEmpty ||
      minRating != null ||
      releaseEra != ReleaseEra.any ||
      languageCode != null ||
      (mediaType == MediaType.movie && movieRuntime != MovieRuntimeFilter.any) ||
      (mediaType == MediaType.tv &&
          tvSeriesStatus != TvSeriesStatusFilter.any) ||
      hideTracked;

  bool get isActive => applied && hasAnyCriteria;

  int get activeCount {
    var count = 0;
    if (sortBy != DiscoverSortOption.popular) count++;
    if (genreKeys.isNotEmpty) count += genreKeys.length;
    if (minRating != null) count++;
    if (releaseEra != ReleaseEra.any) count++;
    if (languageCode != null) count++;
    if (mediaType == MediaType.movie && movieRuntime != MovieRuntimeFilter.any) {
      count++;
    }
    if (mediaType == MediaType.tv &&
        tvSeriesStatus != TvSeriesStatusFilter.any) {
      count++;
    }
    if (hideTracked) count++;
    return count;
  }

  DiscoverFilter copyWith({
    MediaType? mediaType,
    DiscoverSortOption? sortBy,
    Set<String>? genreKeys,
    double? minRating,
    bool clearMinRating = false,
    ReleaseEra? releaseEra,
    int? customYear,
    bool clearCustomYear = false,
    int? startYear,
    int? endYear,
    bool clearYearRange = false,
    String? languageCode,
    bool clearLanguageCode = false,
    MovieRuntimeFilter? movieRuntime,
    TvSeriesStatusFilter? tvSeriesStatus,
    bool? hideTracked,
    bool? applied,
  }) {
    return DiscoverFilter(
      mediaType: mediaType ?? this.mediaType,
      sortBy: sortBy ?? this.sortBy,
      genreKeys: genreKeys ?? this.genreKeys,
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      releaseEra: releaseEra ?? this.releaseEra,
      customYear: clearCustomYear ? null : (customYear ?? this.customYear),
      startYear: clearYearRange ? null : (startYear ?? this.startYear),
      endYear: clearYearRange ? null : (endYear ?? this.endYear),
      languageCode:
          clearLanguageCode ? null : (languageCode ?? this.languageCode),
      movieRuntime: movieRuntime ?? this.movieRuntime,
      tvSeriesStatus: tvSeriesStatus ?? this.tvSeriesStatus,
      hideTracked: hideTracked ?? this.hideTracked,
      applied: applied ?? this.applied,
    );
  }

  /// Formatted display label for the selected release year / interval, if any.
  String? releasePeriodLabel({DateTime? now}) {
    return switch (releaseEra) {
      ReleaseEra.any => null,
      ReleaseEra.thisYear => '${(now ?? DateTime.now()).year}',
      ReleaseEra.twenties => '2020s',
      ReleaseEra.tens => '2010s',
      ReleaseEra.classic => 'Classic',
      ReleaseEra.customYear => customYear != null ? '$customYear' : null,
      ReleaseEra.yearRange => (startYear != null && endYear != null)
          ? '${startYear! <= endYear! ? startYear! : endYear!}–${startYear! <= endYear! ? endYear! : startYear!}'
          : null,
    };
  }

  /// Builds TMDB `/discover/movie` or `/discover/tv` query parameters.
  Map<String, dynamic> toTmdbQueryParameters({
    required int page,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final todayIso = _isoDate(current);
    final isMovie = mediaType == MediaType.movie;
    final dateField = isMovie ? 'primary_release_date' : 'first_air_date';

    final params = <String, dynamic>{
      'language': 'en-US',
      'page': page,
      'include_adult': false,
      'sort_by': sortBy.tmdbSortBy(mediaType),
    };

    // Genre IDs mapped for the selected media type.
    if (genreKeys.isNotEmpty) {
      final tmdbIds = <int>{};
      for (final key in genreKeys) {
        final genre = MediaGenres.byKey(key);
        if (genre != null) {
          tmdbIds.addAll(genre.tmdbIdsFor(mediaType));
        }
      }
      if (tmdbIds.isNotEmpty) {
        final sorted = tmdbIds.toList()..sort();
        params['with_genres'] = sorted.join(',');
      }
    }

    // Minimum rating + sensible vote floor so obscure 1-vote titles don't dominate.
    if (minRating != null) {
      params['vote_average.gte'] = minRating;
      params['vote_count.gte'] = 150;
    } else if (sortBy == DiscoverSortOption.topRated) {
      params['vote_count.gte'] = 250;
    }

    // Release year / era bounds.
    switch (releaseEra) {
      case ReleaseEra.any:
        if (sortBy == DiscoverSortOption.newest) {
          params['$dateField.lte'] = todayIso;
        }
      case ReleaseEra.thisYear:
        params['$dateField.gte'] = '${current.year}-01-01';
        params['$dateField.lte'] = '${current.year}-12-31';
      case ReleaseEra.twenties:
        params['$dateField.gte'] = '2020-01-01';
        params['$dateField.lte'] = '2029-12-31';
      case ReleaseEra.tens:
        params['$dateField.gte'] = '2010-01-01';
        params['$dateField.lte'] = '2019-12-31';
      case ReleaseEra.classic:
        params['$dateField.lte'] = '1999-12-31';
      case ReleaseEra.customYear:
        if (customYear != null) {
          params['$dateField.gte'] = '$customYear-01-01';
          params['$dateField.lte'] = '$customYear-12-31';
        }
      case ReleaseEra.yearRange:
        if (startYear != null && endYear != null) {
          final from = startYear! <= endYear! ? startYear! : endYear!;
          final to = startYear! <= endYear! ? endYear! : startYear!;
          params['$dateField.gte'] = '$from-01-01';
          params['$dateField.lte'] = '$to-12-31';
        }
    }

    if (languageCode != null && languageCode!.isNotEmpty) {
      params['with_original_language'] = languageCode;
    }

    // Type-specific filters.
    if (isMovie) {
      switch (movieRuntime) {
        case MovieRuntimeFilter.any:
          break;
        case MovieRuntimeFilter.short:
          params['with_runtime.lte'] = 90;
        case MovieRuntimeFilter.standard:
          params['with_runtime.gte'] = 90;
          params['with_runtime.lte'] = 130;
        case MovieRuntimeFilter.epic:
          params['with_runtime.gte'] = 130;
      }
    } else {
      // TMDB TV statuses: 0 Returning, 3 Ended; with_type=2 Miniseries.
      switch (tvSeriesStatus) {
        case TvSeriesStatusFilter.any:
          break;
        case TvSeriesStatusFilter.ended:
          params['with_status'] = '3';
        case TvSeriesStatusFilter.returning:
          params['with_status'] = '0';
        case TvSeriesStatusFilter.miniseries:
          params['with_type'] = '2';
      }
    }

    return params;
  }

  static String _isoDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}
