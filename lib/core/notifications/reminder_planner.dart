import '../../app/router/app_routes.dart';
import '../database/app_database.dart';
import '../database/tables/shows_table.dart';
import 'notification_preferences.dart';

enum ReminderTiming {
  weekBefore,
  dayBefore,
  releaseDay,
  weeklyDigest,
}

enum ReminderCategory {
  tvDayBefore,
  tvReleaseDay,
  movieWeekBefore,
  movieDayBefore,
  movieReleaseDay,
  weeklyDigest,
}

/// A deterministic local notification to schedule on-device.
class ScheduledReminder {
  const ScheduledReminder({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.payloadRoute,
    required this.timing,
    required this.category,
  });

  final int id;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final String payloadRoute;
  final ReminderTiming timing;
  final ReminderCategory category;
}

/// Computes upcoming TV, Movie, and Weekly Digest notifications from local Watch List data.
///
/// Capped at [maxReminders] (56 by default) within [horizon] (30 days) to stay safely
/// below iOS's 64-pending-notification OS limit while covering every near-term release.
List<ScheduledReminder> planUpcomingReminders({
  required List<Show> shows,
  required List<Episode> episodes,
  required NotificationSettings settings,
  required DateTime now,
  Duration horizon = const Duration(days: 30),
  int maxReminders = 56,
}) {
  if (!settings.enabled || !settings.hasAnyCategoryEnabled) {
    return const [];
  }

  final cutoff = now.add(horizon);
  final showById = <int, Show>{for (final s in shows) s.localId: s};
  final planned = <ScheduledReminder>[];

  // Track future air/release dates for optional Weekly Watch List Digest.
  final upcomingEpisodeDays = <DateTime>[];
  final upcomingMovieDays = <DateTime>[];

  void scheduleIfInWindow({
    required String stableKey,
    required DateTime scheduledAt,
    required String title,
    required String body,
    required String payloadRoute,
    required ReminderTiming timing,
    required ReminderCategory category,
  }) {
    if (scheduledAt.isAfter(now) && !scheduledAt.isAfter(cutoff)) {
      planned.add(
        ScheduledReminder(
          id: _stableNotificationId(stableKey),
          title: title,
          body: body,
          scheduledAt: scheduledAt,
          payloadRoute: payloadRoute,
          timing: timing,
          category: category,
        ),
      );
    }
  }

  // 1. Unwatched TV episodes from non-dropped shows.
  final tvShowIdsWithFutureEpisodes = <int>{};
  final todayStart = DateTime(now.year, now.month, now.day);

  for (final ep in episodes) {
    if (ep.watched || ep.airDate == null) continue;
    final show = showById[ep.showLocalId];
    if (show == null ||
        show.mediaType != MediaType.tv ||
        show.status == ShowStatus.dropped) {
      continue;
    }

    final localAir = ep.airDate!.toLocal();
    final airDay = DateTime(localAir.year, localAir.month, localAir.day);
    if (!airDay.isBefore(todayStart)) {
      tvShowIdsWithFutureEpisodes.add(show.localId);
    }
    upcomingEpisodeDays.add(airDay);

    final code =
        'S${ep.seasonNumber.toString().padLeft(2, '0')}E${ep.episodeNumber.toString().padLeft(2, '0')}';
    final epLabel = ep.title.isNotEmpty ? '$code • ${ep.title}' : code;
    final baseKey =
        'tv:${show.externalId}:${ep.seasonNumber}:${ep.episodeNumber}';
    final route = AppRoutes.mediaDetailPath(
      mediaType: MediaType.tv,
      externalId: show.externalId,
    );

    if (settings.tvEpisodeDayBefore) {
      final beforeDay = airDay.subtract(const Duration(days: 1));
      scheduleIfInWindow(
        stableKey: '$baseKey:before',
        scheduledAt: DateTime(
          beforeDay.year,
          beforeDay.month,
          beforeDay.day,
          settings.dayBeforeHour,
          settings.dayBeforeMinute,
        ),
        title: 'Tomorrow • ${show.title}',
        body: '$epLabel airs tomorrow',
        payloadRoute: route,
        timing: ReminderTiming.dayBefore,
        category: ReminderCategory.tvDayBefore,
      );
    }

    if (settings.tvEpisodeReleaseDay) {
      scheduleIfInWindow(
        stableKey: '$baseKey:day',
        scheduledAt: DateTime(
          airDay.year,
          airDay.month,
          airDay.day,
          settings.releaseHour,
          settings.releaseMinute,
        ),
        title: 'Airs Today • ${show.title}',
        body: '$epLabel is out today',
        payloadRoute: route,
        timing: ReminderTiming.releaseDay,
        category: ReminderCategory.tvReleaseDay,
      );
    }
  }

  // 1b. Unreleased TV shows with a future premiere date and no episode rows yet.
  for (final show in shows) {
    if (show.mediaType != MediaType.tv ||
        show.status == ShowStatus.dropped ||
        show.releaseDate == null ||
        tvShowIdsWithFutureEpisodes.contains(show.localId)) {
      continue;
    }

    final localPremiere = show.releaseDate!.toLocal();
    final premiereDay =
        DateTime(localPremiere.year, localPremiere.month, localPremiere.day);
    if (premiereDay.isBefore(todayStart)) continue;
    upcomingEpisodeDays.add(premiereDay);

    final baseKey = 'tv_premiere:${show.externalId}';
    final route = AppRoutes.mediaDetailPath(
      mediaType: MediaType.tv,
      externalId: show.externalId,
    );

    if (settings.tvEpisodeDayBefore) {
      final beforeDay = premiereDay.subtract(const Duration(days: 1));
      scheduleIfInWindow(
        stableKey: '$baseKey:before',
        scheduledAt: DateTime(
          beforeDay.year,
          beforeDay.month,
          beforeDay.day,
          settings.dayBeforeHour,
          settings.dayBeforeMinute,
        ),
        title: 'Premieres Tomorrow • ${show.title}',
        body: 'Series premiere airs tomorrow — on your Watch List',
        payloadRoute: route,
        timing: ReminderTiming.dayBefore,
        category: ReminderCategory.tvDayBefore,
      );
    }

    if (settings.tvEpisodeReleaseDay) {
      scheduleIfInWindow(
        stableKey: '$baseKey:day',
        scheduledAt: DateTime(
          premiereDay.year,
          premiereDay.month,
          premiereDay.day,
          settings.releaseHour,
          settings.releaseMinute,
        ),
        title: 'Premieres Today • ${show.title}',
        body: 'Series premiere is out today!',
        payloadRoute: route,
        timing: ReminderTiming.releaseDay,
        category: ReminderCategory.tvReleaseDay,
      );
    }
  }

  // 2. Unwatched movies from non-dropped Watch List entries.
  for (final movie in shows) {
    if (movie.mediaType != MediaType.movie ||
        movie.status == ShowStatus.completed ||
        movie.status == ShowStatus.dropped ||
        movie.releaseDate == null) {
      continue;
    }

    final localRelease = movie.releaseDate!.toLocal();
    final releaseDay =
        DateTime(localRelease.year, localRelease.month, localRelease.day);
    upcomingMovieDays.add(releaseDay);

    final baseKey = 'movie:${movie.externalId}';
    final route = AppRoutes.mediaDetailPath(
      mediaType: MediaType.movie,
      externalId: movie.externalId,
    );

    if (settings.movieWeekBefore) {
      final weekBeforeDay = releaseDay.subtract(const Duration(days: 7));
      scheduleIfInWindow(
        stableKey: '$baseKey:week',
        scheduledAt: DateTime(
          weekBeforeDay.year,
          weekBeforeDay.month,
          weekBeforeDay.day,
          settings.dayBeforeHour,
          settings.dayBeforeMinute,
        ),
        title: '1 Week Away • ${movie.title}',
        body: 'Releases in 7 days — on your Watch List',
        payloadRoute: route,
        timing: ReminderTiming.weekBefore,
        category: ReminderCategory.movieWeekBefore,
      );
    }

    if (settings.movieDayBefore) {
      final beforeDay = releaseDay.subtract(const Duration(days: 1));
      scheduleIfInWindow(
        stableKey: '$baseKey:before',
        scheduledAt: DateTime(
          beforeDay.year,
          beforeDay.month,
          beforeDay.day,
          settings.dayBeforeHour,
          settings.dayBeforeMinute,
        ),
        title: 'Tomorrow • ${movie.title}',
        body: 'Releases tomorrow — on your Watch List',
        payloadRoute: route,
        timing: ReminderTiming.dayBefore,
        category: ReminderCategory.movieDayBefore,
      );
    }

    if (settings.movieReleaseDay) {
      scheduleIfInWindow(
        stableKey: '$baseKey:day',
        scheduledAt: DateTime(
          releaseDay.year,
          releaseDay.month,
          releaseDay.day,
          settings.releaseHour,
          settings.releaseMinute,
        ),
        title: 'Out Today • ${movie.title}',
        body: 'Now released — ready to watch on NextEp',
        payloadRoute: route,
        timing: ReminderTiming.releaseDay,
        category: ReminderCategory.movieReleaseDay,
      );
    }
  }

  // 3. Optional Weekly Watch List Digest (Sundays at 7:00 PM summarizing next 7 days).
  if (settings.weeklyDigest) {
    final daysUntilSunday = (DateTime.sunday - now.weekday) % 7;
    var digestDate = DateTime(now.year, now.month, now.day)
        .add(Duration(days: daysUntilSunday));
    var scheduledAt = DateTime(
      digestDate.year,
      digestDate.month,
      digestDate.day,
      19,
      0,
    );
    if (!scheduledAt.isAfter(now)) {
      digestDate = digestDate.add(const Duration(days: 7));
      scheduledAt = DateTime(
        digestDate.year,
        digestDate.month,
        digestDate.day,
        19,
        0,
      );
    }

    while (!scheduledAt.isAfter(cutoff)) {
      final windowStart = digestDate;
      final windowEnd = digestDate.add(const Duration(days: 7));
      final epCount = upcomingEpisodeDays
          .where((d) => !d.isBefore(windowStart) && d.isBefore(windowEnd))
          .length;
      final movieCount = upcomingMovieDays
          .where((d) => !d.isBefore(windowStart) && d.isBefore(windowEnd))
          .length;

      if (epCount > 0 || movieCount > 0) {
        final parts = <String>[
          if (epCount > 0) '$epCount ${epCount == 1 ? 'episode' : 'episodes'}',
          if (movieCount > 0)
            '$movieCount ${movieCount == 1 ? 'movie' : 'movies'}',
        ];
        scheduleIfInWindow(
          stableKey:
              'digest:${digestDate.year}-${digestDate.month}-${digestDate.day}',
          scheduledAt: scheduledAt,
          title: 'Your Week on NextEp',
          body: '${parts.join(' and ')} on your Watch List release this week.',
          payloadRoute: AppRoutes.calendar,
          timing: ReminderTiming.weeklyDigest,
          category: ReminderCategory.weeklyDigest,
        );
      }

      digestDate = digestDate.add(const Duration(days: 7));
      scheduledAt = DateTime(
        digestDate.year,
        digestDate.month,
        digestDate.day,
        19,
        0,
      );
    }
  }

  planned.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  if (planned.length > maxReminders) {
    return planned.sublist(0, maxReminders);
  }
  return planned;
}

/// Deterministic positive 31-bit FNV-1a hash for stable notification IDs.
int _stableNotificationId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  // Reserve 0 and 999999 for test/ad-hoc notifications.
  return hash == 0 || hash == 999999 ? 1 : hash;
}
