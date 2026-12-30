import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/notifications/notification_preferences.dart';
import 'package:nextep/core/notifications/reminder_planner.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Wednesday, Dec 30, 2026 12:00
  final now = DateTime(2026, 12, 30, 12);

  Show makeShow({
    required int id,
    required String title,
    MediaType mediaType = MediaType.tv,
    ShowStatus status = ShowStatus.watching,
    DateTime? releaseDate,
  }) {
    return Show(
      localId: id,
      source: MediaSource.tmdb,
      externalId: 'ext_$id',
      mediaType: mediaType,
      title: title,
      overview: '',
      posterPath: null,
      backdropPath: null,
      releaseDate: releaseDate,
      voteAverage: 8.0,
      voteCount: 100,
      isFavorite: false,
      genreIds: '',
      status: status,
      lastSyncedAt: now,
    );
  }

  Episode makeEpisode({
    required int id,
    required int showId,
    required int season,
    required int episode,
    required String title,
    DateTime? airDate,
    bool watched = false,
  }) {
    return Episode(
      localId: id,
      showLocalId: showId,
      seasonNumber: season,
      episodeNumber: episode,
      title: title,
      airDate: airDate,
      watched: watched,
      watchedAt: watched ? now : null,
    );
  }

  group('planUpcomingReminders', () {
    final shows = [
      makeShow(id: 1, title: 'Harry Potter'),
      makeShow(
        id: 2,
        title: 'Dune: Part Three',
        mediaType: MediaType.movie,
        releaseDate: DateTime(2027, 1, 10),
      ),
      makeShow(id: 3, title: 'Dropped Show', status: ShowStatus.dropped),
      makeShow(
        id: 4,
        title: 'Watched Movie',
        mediaType: MediaType.movie,
        status: ShowStatus.completed,
        releaseDate: DateTime(2027, 1, 2),
      ),
    ];

    final episodes = [
      makeEpisode(
        id: 10,
        showId: 1,
        season: 1,
        episode: 3,
        title: 'Episode 3',
        airDate: DateTime(2027, 1, 5),
      ),
      makeEpisode(
        id: 11,
        showId: 1,
        season: 1,
        episode: 4,
        title: 'Watched Early',
        airDate: DateTime(2027, 1, 12),
        watched: true,
      ),
      makeEpisode(
        id: 12,
        showId: 3,
        season: 1,
        episode: 1,
        title: 'Ignored',
        airDate: DateTime(2027, 1, 2),
      ),
      makeEpisode(
        id: 13,
        showId: 1,
        season: 1,
        episode: 9,
        title: 'Way Later',
        airDate: DateTime(2027, 6, 1),
      ),
    ];

    test('schedules TV, Movie (1-week, 1-day, day-of), and Weekly Digest', () {
      const settings = NotificationSettings(
        enabled: true,
        tvEpisodeDayBefore: true,
        tvEpisodeReleaseDay: true,
        movieWeekBefore: true,
        movieDayBefore: true,
        movieReleaseDay: true,
        weeklyDigest: true,
        dayBeforeHour: 18,
        dayBeforeMinute: 0,
        releaseHour: 9,
        releaseMinute: 0,
      );

      final reminders = planUpcomingReminders(
        shows: shows,
        episodes: episodes,
        settings: settings,
        now: now,
      );

      final categories = reminders.map((r) => r.category).toList();
      expect(categories, contains(ReminderCategory.tvDayBefore));
      expect(categories, contains(ReminderCategory.tvReleaseDay));
      expect(categories, contains(ReminderCategory.movieWeekBefore));
      expect(categories, contains(ReminderCategory.movieDayBefore));
      expect(categories, contains(ReminderCategory.movieReleaseDay));
      expect(categories, contains(ReminderCategory.weeklyDigest));

      final movieWeek = reminders.firstWhere(
        (r) => r.category == ReminderCategory.movieWeekBefore,
      );
      expect(movieWeek.title, '1 Week Away • Dune: Part Three');
      expect(movieWeek.scheduledAt, DateTime(2027, 1, 3, 18));

      final digest = reminders.firstWhere(
        (r) => r.category == ReminderCategory.weeklyDigest,
      );
      // Sunday Jan 3, 2027 at 19:00 covers Jan 3..Jan 9 (Harry Potter Ep 3 on Jan 5).
      expect(digest.title, 'Your Week on NextEp');
      expect(digest.scheduledAt, DateTime(2027, 1, 3, 19));
      expect(digest.body, contains('1 episode'));
      expect(digest.payloadRoute, '/calendar');
    });

    test('honors each individual notification switch in isolation', () {
      final onlyMovieWeek = planUpcomingReminders(
        shows: shows,
        episodes: episodes,
        settings: const NotificationSettings(
          enabled: true,
          tvEpisodeDayBefore: false,
          tvEpisodeReleaseDay: false,
          movieWeekBefore: true,
          movieDayBefore: false,
          movieReleaseDay: false,
          weeklyDigest: false,
        ),
        now: now,
      );
      expect(onlyMovieWeek, hasLength(1));
      expect(onlyMovieWeek.single.category, ReminderCategory.movieWeekBefore);

      final onlyTvToday = planUpcomingReminders(
        shows: shows,
        episodes: episodes,
        settings: const NotificationSettings(
          enabled: true,
          tvEpisodeDayBefore: false,
          tvEpisodeReleaseDay: true,
          movieWeekBefore: false,
          movieDayBefore: false,
          movieReleaseDay: false,
          weeklyDigest: false,
        ),
        now: now,
      );
      expect(onlyTvToday, hasLength(1));
      expect(onlyTvToday.single.category, ReminderCategory.tvReleaseDay);
    });

    test('returns empty list when disabled or all switches are off', () {
      expect(
        planUpcomingReminders(
          shows: shows,
          episodes: episodes,
          settings: const NotificationSettings(enabled: false),
          now: now,
        ),
        isEmpty,
      );

      expect(
        planUpcomingReminders(
          shows: shows,
          episodes: episodes,
          settings: const NotificationSettings(
            enabled: true,
            tvEpisodeDayBefore: false,
            tvEpisodeReleaseDay: false,
            movieWeekBefore: false,
            movieDayBefore: false,
            movieReleaseDay: false,
            weeklyDigest: false,
          ),
          now: now,
        ),
        isEmpty,
      );
    });
  });

  group('NotificationSettingsController', () {
    test('persists all granular toggles and custom reminder times', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final first = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(first.dispose);

      final ctrl = first.read(notificationSettingsProvider.notifier);
      await ctrl.setEnabled(true);
      await ctrl.setTvEpisodeDayBefore(false);
      await ctrl.setMovieWeekBefore(false);
      await ctrl.setWeeklyDigest(true);
      await ctrl.setReleaseTime(const TimeOfDay(hour: 10, minute: 30));

      final second = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(second.dispose);

      final loaded = second.read(notificationSettingsProvider);
      expect(loaded.enabled, isTrue);
      expect(loaded.tvEpisodeDayBefore, isFalse);
      expect(loaded.tvEpisodeReleaseDay, isTrue);
      expect(loaded.movieWeekBefore, isFalse);
      expect(loaded.movieDayBefore, isTrue);
      expect(loaded.movieReleaseDay, isTrue);
      expect(loaded.weeklyDigest, isTrue);
      expect(loaded.releaseHour, 10);
      expect(loaded.releaseMinute, 30);
    });

    test('migrates legacy Phase 3.5 JSON cleanly', () {
      final migrated = NotificationSettings.fromJson({
        'enabled': true,
        'notifyDayBefore': false,
        'notifyOnReleaseDay': true,
        'releaseHour': 8,
        'releaseMinute': 15,
      });
      expect(migrated.enabled, isTrue);
      expect(migrated.tvEpisodeDayBefore, isFalse);
      expect(migrated.movieDayBefore, isFalse);
      expect(migrated.tvEpisodeReleaseDay, isTrue);
      expect(migrated.movieReleaseDay, isTrue);
      expect(migrated.releaseHour, 8);
      expect(migrated.releaseMinute, 15);
    });
  });
}
