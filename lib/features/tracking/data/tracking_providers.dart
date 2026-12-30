import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';

/// Reactive stream of every episode cached in Drift across all tracked shows.
final allTrackedEpisodesProvider = StreamProvider<List<Episode>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchAllEpisodes();
});

/// Represents a tracked TV show with computed "Up Next" episode and season progress.
class ShowUpNextItem {
  const ShowUpNextItem({
    required this.show,
    required this.nextEpisode,
    required this.unwatchedAiredCount,
    required this.watchedCount,
    required this.totalEpisodesCount,
    required this.seasonWatchedCount,
    required this.seasonTotalCount,
  });

  final Show show;
  final Episode? nextEpisode;
  final int unwatchedAiredCount;
  final int watchedCount;
  final int totalEpisodesCount;
  final int seasonWatchedCount;
  final int seasonTotalCount;

  bool get hasUnwatchedAired => nextEpisode != null;

  double get seasonProgress {
    if (seasonTotalCount <= 0) {
      if (totalEpisodesCount <= 0) return 0;
      return watchedCount / totalEpisodesCount;
    }
    return seasonWatchedCount / seasonTotalCount;
  }
}

/// Entry displayed on the Calendar or Upcoming feeds (either a TV episode or a movie).
class CalendarEntry {
  const CalendarEntry({
    required this.date,
    required this.show,
    this.episode,
  });

  final DateTime date;
  final Show show;
  final Episode? episode;

  bool get isMovie => episode == null;
  bool get isEpisode => episode != null;
}

/// Entries grouped by calendar day (local date normalized to Y-M-D).
class CalendarDayGroup {
  const CalendarDayGroup({
    required this.day,
    required this.entries,
  });

  final DateTime day;
  final List<CalendarEntry> entries;
}

/// Aggregate local statistics displayed in Profile.
class ProfileStats {
  const ProfileStats({
    required this.totalShows,
    required this.totalMovies,
    required this.episodesWatched,
    required this.moviesWatched,
    required this.favoritesCount,
    required this.statusCounts,
  });

  final int totalShows;
  final int totalMovies;
  final int episodesWatched;
  final int moviesWatched;
  final int favoritesCount;
  final Map<ShowStatus, int> statusCounts;
}

/// Pure helper computing Up Next items for all tracked TV shows.
List<ShowUpNextItem> computeTvUpNextItems({
  required List<Show> shows,
  required List<Episode> episodes,
  required DateTime now,
}) {
  final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
  final episodesByShow = <int, List<Episode>>{};
  for (final ep in episodes) {
    (episodesByShow[ep.showLocalId] ??= []).add(ep);
  }

  final tvShows = shows.where((s) => s.mediaType == MediaType.tv).toList();
  final items = <ShowUpNextItem>[];

  for (final show in tvShows) {
    final showEps = List<Episode>.from(episodesByShow[show.localId] ?? const [])
      ..sort((a, b) {
        final sCmp = a.seasonNumber.compareTo(b.seasonNumber);
        if (sCmp != 0) return sCmp;
        return a.episodeNumber.compareTo(b.episodeNumber);
      });

    final watchedCount = showEps.where((e) => e.watched).length;

    bool isAired(Episode ep) {
      final air = ep.airDate;
      if (air == null) return true;
      final localAir = air.toLocal();
      return !localAir.isAfter(todayEnd);
    }

    final unwatchedAired =
        showEps.where((e) => !e.watched && isAired(e)).toList();
    final nextEp = unwatchedAired.isNotEmpty ? unwatchedAired.first : null;

    var seasonWatched = 0;
    var seasonTotal = 0;
    if (nextEp != null) {
      final seasonEps =
          showEps.where((e) => e.seasonNumber == nextEp.seasonNumber).toList();
      seasonTotal = seasonEps.length;
      seasonWatched = seasonEps.where((e) => e.watched).length;
    } else if (showEps.isNotEmpty) {
      final lastSeason = showEps.last.seasonNumber;
      final seasonEps =
          showEps.where((e) => e.seasonNumber == lastSeason).toList();
      seasonTotal = seasonEps.length;
      seasonWatched = seasonEps.where((e) => e.watched).length;
    }

    items.add(
      ShowUpNextItem(
        show: show,
        nextEpisode: nextEp,
        unwatchedAiredCount: unwatchedAired.length,
        watchedCount: watchedCount,
        totalEpisodesCount: showEps.length,
        seasonWatchedCount: seasonWatched,
        seasonTotalCount: seasonTotal,
      ),
    );
  }

  // Sort: shows with unwatched aired episodes first (watching before others),
  // then alphabetically.
  items.sort((a, b) {
    final aActive = a.hasUnwatchedAired && a.show.status == ShowStatus.watching;
    final bActive = b.hasUnwatchedAired && b.show.status == ShowStatus.watching;
    if (aActive != bActive) return aActive ? -1 : 1;
    if (a.hasUnwatchedAired != b.hasUnwatchedAired) {
      return a.hasUnwatchedAired ? -1 : 1;
    }
    return a.show.title.toLowerCase().compareTo(b.show.title.toLowerCase());
  });

  return items;
}

/// Pure helper grouping tracked TV episodes and/or tracked movies by local day.
List<CalendarDayGroup> computeCalendarGroups({
  required List<Show> shows,
  required List<Episode> episodes,
  required DateTime now,
  bool includeTv = true,
  bool includeMovies = true,
  bool includeRecentPast = false,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final minDay =
      includeRecentPast ? today.subtract(const Duration(days: 7)) : today;

  final showById = <int, Show>{for (final s in shows) s.localId: s};
  final grouped = <DateTime, List<CalendarEntry>>{};

  if (includeTv) {
    for (final ep in episodes) {
      final airDate = ep.airDate;
      if (airDate == null) continue;
      final show = showById[ep.showLocalId];
      if (show == null || show.mediaType != MediaType.tv) continue;
      if (show.status == ShowStatus.dropped) continue;

      final local = airDate.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (day.isBefore(minDay)) continue;

      (grouped[day] ??= []).add(
        CalendarEntry(date: local, show: show, episode: ep),
      );
    }
  }

  if (includeMovies) {
    for (final show in shows) {
      if (show.mediaType != MediaType.movie) continue;
      if (show.status == ShowStatus.dropped) continue;
      final releaseDate = show.releaseDate;
      if (releaseDate == null) continue;

      final local = releaseDate.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (day.isBefore(minDay)) continue;

      (grouped[day] ??= []).add(
        CalendarEntry(date: local, show: show),
      );
    }
  }

  final sortedDays = grouped.keys.toList()..sort();
  return sortedDays.map((day) {
    final entries = grouped[day]!
      ..sort((a, b) => a.show.title.compareTo(b.show.title));
    return CalendarDayGroup(day: day, entries: entries);
  }).toList();
}

/// Pure helper computing Profile statistics from tracked shows and episodes.
ProfileStats computeProfileStats({
  required List<Show> shows,
  required List<Episode> episodes,
}) {
  final tvShows = shows.where((s) => s.mediaType == MediaType.tv);
  final movies = shows.where((s) => s.mediaType == MediaType.movie);
  final statusCounts = <ShowStatus, int>{
    for (final status in ShowStatus.values) status: 0,
  };
  var favorites = 0;
  for (final s in shows) {
    statusCounts[s.status] = (statusCounts[s.status] ?? 0) + 1;
    if (s.isFavorite) favorites++;
  }

  return ProfileStats(
    totalShows: tvShows.length,
    totalMovies: movies.length,
    episodesWatched: episodes.where((e) => e.watched).length,
    moviesWatched:
        movies.where((m) => m.status == ShowStatus.completed).length,
    favoritesCount: favorites,
    statusCounts: statusCounts,
  );
}

final tvUpNextItemsProvider = Provider<AsyncValue<List<ShowUpNextItem>>>((ref) {
  final showsAsync = ref.watch(libraryShowsProvider);
  final episodesAsync = ref.watch(allTrackedEpisodesProvider);

  return showsAsync.when(
    loading: () => const AsyncLoading(),
    error: AsyncError.new,
    data: (shows) => episodesAsync.when(
      loading: () => const AsyncLoading(),
      error: AsyncError.new,
      data: (episodes) => AsyncData(
        computeTvUpNextItems(
          shows: shows,
          episodes: episodes,
          now: DateTime.now(),
        ),
      ),
    ),
  );
});

final trackedMoviesProvider = Provider<AsyncValue<List<Show>>>((ref) {
  final showsAsync = ref.watch(libraryShowsProvider);
  return showsAsync.whenData(
    (shows) => shows.where((s) => s.mediaType == MediaType.movie).toList(),
  );
});

final profileStatsProvider = Provider<ProfileStats>((ref) {
  final shows = ref.watch(libraryShowsProvider).value ?? const <Show>[];
  final episodes =
      ref.watch(allTrackedEpisodesProvider).value ?? const <Episode>[];
  return computeProfileStats(shows: shows, episodes: episodes);
});

/// Returns `true` when a movie has a known release date strictly after today.
bool isMovieUnreleased(Show movie, {DateTime? now}) {
  if (movie.mediaType != MediaType.movie) return false;
  final release = movie.releaseDate;
  if (release == null) return false;
  final refNow = now ?? DateTime.now();
  final today = DateTime(refNow.year, refNow.month, refNow.day);
  final local = release.toLocal();
  final releaseDay = DateTime(local.year, local.month, local.day);
  return releaseDay.isAfter(today);
}

/// Formats a local calendar day relative to today (`Today`, `Tomorrow`, or `Mon, Jan 5`).
String formatCalendarDayHeading(DateTime day, {DateTime? now}) {
  final refNow = now ?? DateTime.now();
  final today = DateTime(refNow.year, refNow.month, refNow.day);
  final diff = day.difference(today).inDays;

  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';

  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final wd = weekdays[day.weekday - 1];
  final mo = months[day.month - 1];
  final yearSuffix = day.year == today.year ? '' : ', ${day.year}';
  return '$wd, $mo ${day.day}$yearSuffix';
}
