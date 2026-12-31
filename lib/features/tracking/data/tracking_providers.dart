import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/preferences/preferences_provider.dart';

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

/// A tracked TV show that is continuing (`Returning Series`, `In Production`,
/// `Planned`) or unreleased, without a scheduled future episode date yet.
class ContinuingShowUpcomingItem {
  const ContinuingShowUpcomingItem({
    required this.show,
    required this.statusLabel,
    this.premiereDate,
  });

  final Show show;
  final String statusLabel;
  final DateTime? premiereDate;

  bool get hasPremiereDate => premiereDate != null;
}

/// Computes tracked continuing or unreleased TV shows that do NOT already appear
/// in dated upcoming episode groups, so users can see returning series waiting
/// for their next season or premiere date inside `Shows → UPCOMING`.
List<ContinuingShowUpcomingItem> computeContinuingShowsUpcoming({
  required List<Show> shows,
  required List<Episode> episodes,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final showIdsWithFutureEpisodes = <int>{};

  for (final ep in episodes) {
    final air = ep.airDate;
    if (air == null) continue;
    final local = air.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    if (!day.isBefore(today)) {
      showIdsWithFutureEpisodes.add(ep.showLocalId);
    }
  }

  final result = <ContinuingShowUpcomingItem>[];
  for (final show in shows) {
    if (show.mediaType != MediaType.tv) continue;
    if (show.status == ShowStatus.dropped) continue;
    if (showIdsWithFutureEpisodes.contains(show.localId)) continue;

    final localPremiere = show.releaseDate?.toLocal();
    final premiereDay = localPremiere == null
        ? null
        : DateTime(localPremiere.year, localPremiere.month, localPremiere.day);
    final isFuturePremiere =
        premiereDay != null && !premiereDay.isBefore(today);
    final isContinuing = isContinuingProductionStatus(show.productionStatus);

    if (!isContinuing && !isFuturePremiere) continue;

    final rawStatus = show.productionStatus?.trim();
    final label = (rawStatus != null && rawStatus.isNotEmpty)
        ? rawStatus
        : (isFuturePremiere ? 'Upcoming Series' : 'Returning Series');

    result.add(
      ContinuingShowUpcomingItem(
        show: show,
        statusLabel: label,
        premiereDate: isFuturePremiere ? premiereDay : null,
      ),
    );
  }

  // Sort future-dated premieres soonest-first, then TBA returning shows A–Z.
  result.sort((a, b) {
    if (a.hasPremiereDate != b.hasPremiereDate) {
      return a.hasPremiereDate ? -1 : 1;
    }
    if (a.premiereDate != null && b.premiereDate != null) {
      final cmp = a.premiereDate!.compareTo(b.premiereDate!);
      if (cmp != 0) return cmp;
    }
    return a.show.title.toLowerCase().compareTo(b.show.title.toLowerCase());
  });

  return result;
}

/// Formats a compact countdown badge for an upcoming release/air date.
String formatReleaseCountdown(DateTime targetDate, {DateTime? now}) {
  final refNow = now ?? DateTime.now();
  final today = DateTime(refNow.year, refNow.month, refNow.day);
  final local = targetDate.toLocal();
  final target = DateTime(local.year, local.month, local.day);
  final diff = target.difference(today).inDays;

  if (diff <= 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff < 14) return 'In ${diff}d';
  if (diff < 60) return 'In ${(diff / 7).round()}w';
  final months = (diff / 30).round();
  return 'In ${months}mo';
}

/// Formats an exact local release/air date (`Jan 14` or `Jan 14, 2027`).
String formatExactReleaseDate(DateTime date, {DateTime? now}) {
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
  final refYear = (now ?? DateTime.now()).year;
  final local = date.toLocal();
  final mo = months[local.month - 1];
  if (local.year == refYear) {
    return '$mo ${local.day}';
  }
  return '$mo ${local.day}, ${local.year}';
}

/// Throttled once-daily background sync (plus manual pull-to-refresh) for
/// tracked continuing TV shows so newly announced seasons appear automatically.
class ContinuingShowsSyncController extends Notifier<bool> {
  static const String lastSyncStorageKey = 'nextep_continuing_shows_sync_ms';
  static const Duration autoSyncInterval = Duration(hours: 24);

  bool _sessionChecked = false;

  @override
  bool build() => false;

  Future<void> syncOnStartupIfDue() async {
    if (_sessionChecked || state) return;
    _sessionChecked = true;

    final prefs = ref.read(sharedPreferencesProvider);
    final lastMs = prefs.getInt(lastSyncStorageKey);
    if (lastMs != null) {
      final elapsed = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(lastMs));
      if (elapsed < autoSyncInterval) return;
    }

    await refreshNow(forceRefresh: false);
  }

  Future<({int refreshedCount, int newEpisodesCount, int returnedToWatching})>
      refreshNow({bool forceRefresh = true}) async {
    if (state) {
      return (refreshedCount: 0, newEpisodesCount: 0, returnedToWatching: 0);
    }
    state = true;
    try {
      final repo = ref.read(metadataRepositoryProvider);
      final result = await repo.refreshContinuingTvShows(
        forceRefresh: forceRefresh,
      );
      await ref.read(sharedPreferencesProvider).setInt(
            lastSyncStorageKey,
            DateTime.now().millisecondsSinceEpoch,
          );
      return result;
    } finally {
      state = false;
    }
  }
}

final continuingShowsSyncProvider =
    NotifierProvider<ContinuingShowsSyncController, bool>(
  ContinuingShowsSyncController.new,
);
