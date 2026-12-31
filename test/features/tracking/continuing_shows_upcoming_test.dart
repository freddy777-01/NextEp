import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/backup/backup_engine.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/backup_state_table.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/metadata_providers.dart';
import 'package:nextep/core/notifications/notification_preferences.dart';
import 'package:nextep/core/notifications/reminder_planner.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/features/shows/presentation/shows_screen.dart';
import 'package:nextep/features/tracking/data/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 31, 10, 0);

  Show makeTv({
    required int id,
    required String title,
    ShowStatus status = ShowStatus.completed,
    String? productionStatus,
    DateTime? releaseDate,
  }) {
    return Show(
      localId: id,
      source: MediaSource.tmdb,
      externalId: 'tv_$id',
      mediaType: MediaType.tv,
      title: title,
      overview: '',
      posterPath: null,
      backdropPath: null,
      releaseDate: releaseDate,
      voteAverage: 8.4,
      voteCount: 400,
      isFavorite: false,
      genreIds: '18',
      productionStatus: productionStatus,
      status: status,
      lastSyncedAt: now,
    );
  }

  group('Production status & continuing TV shows UPCOMING logic', () {
    test('classifies TMDB continuing vs ended statuses accurately', () {
      expect(isContinuingProductionStatus('Returning Series'), isTrue);
      expect(isContinuingProductionStatus('In Production'), isTrue);
      expect(isContinuingProductionStatus('Planned'), isTrue);
      expect(isContinuingProductionStatus('Ended'), isFalse);
      expect(isEndedProductionStatus('Ended'), isTrue);
      expect(isEndedProductionStatus('Canceled'), isTrue);
    });

    test(
      'computeContinuingShowsUpcoming surfaces returning TBA & unreleased TV shows, skipping ended, dropped, and already-dated series',
      () {
        final shows = [
          makeTv(
            id: 1,
            title: 'Severance',
            status: ShowStatus.completed,
            productionStatus: 'Returning Series',
          ),
          makeTv(
            id: 2,
            title: 'Knight of the Seven Kingdoms',
            status: ShowStatus.wishlist,
            productionStatus: 'In Production',
            releaseDate: DateTime(2027, 1, 15),
          ),
          makeTv(
            id: 3,
            title: 'Breaking Bad',
            status: ShowStatus.completed,
            productionStatus: 'Ended',
          ),
          makeTv(
            id: 4,
            title: 'Dropped Show',
            status: ShowStatus.dropped,
            productionStatus: 'Returning Series',
          ),
          makeTv(
            id: 5,
            title: 'Has Future Episode',
            status: ShowStatus.watching,
            productionStatus: 'Returning Series',
          ),
        ];

        final episodes = [
          Episode(
            localId: 100,
            showLocalId: 5,
            seasonNumber: 2,
            episodeNumber: 1,
            title: 'Premiere',
            airDate: DateTime(2027, 1, 5),
            watched: false,
            watchedAt: null,
          ),
        ];

        final items = computeContinuingShowsUpcoming(
          shows: shows,
          episodes: episodes,
          now: now,
        );

        expect(items.length, 2);
        // Future-dated premiere sorts first.
        expect(items[0].show.title, 'Knight of the Seven Kingdoms');
        expect(items[0].premiereDate, DateTime(2027, 1, 15));
        // TBA Returning Series follows.
        expect(items[1].show.title, 'Severance');
        expect(items[1].premiereDate, isNull);
        expect(items[1].statusLabel, 'Returning Series');
      },
    );

    test(
      'planUpcomingReminders schedules premiere reminders for unreleased TV shows without episode rows yet',
      () {
        final unreleasedShow = makeTv(
          id: 10,
          title: 'Future Drama',
          status: ShowStatus.wishlist,
          productionStatus: 'Planned',
          releaseDate: DateTime(2027, 1, 8),
        );

        final reminders = planUpcomingReminders(
          shows: [unreleasedShow],
          episodes: const [],
          settings: const NotificationSettings(
            enabled: true,
            tvEpisodeDayBefore: true,
            tvEpisodeReleaseDay: true,
            movieWeekBefore: false,
            movieDayBefore: false,
            movieReleaseDay: false,
            weeklyDigest: false,
          ),
          now: now,
        );

        expect(reminders.length, 2);
        expect(reminders.first.title, 'Premieres Tomorrow • Future Drama');
        expect(reminders.last.title, 'Premieres Today • Future Drama');
      },
    );

    test('BackupEngine preserves productionStatus through export and restore',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final db1 = AppDatabase(NativeDatabase.memory());
      addTearDown(db1.close);

      await db1.upsertShowPreservingUserState(
        source: MediaSource.tmdb,
        externalId: '95396',
        mediaType: MediaType.tv,
        title: 'Severance',
        overview: 'Workplace thriller',
        productionStatus: 'Returning Series',
        initialStatus: ShowStatus.completed,
      );

      final engine1 = BackupEngine(database: db1, preferences: prefs);
      final exported = await engine1.exportBytes();

      final db2 = AppDatabase(NativeDatabase.memory());
      addTearDown(db2.close);
      final engine2 = BackupEngine(database: db2, preferences: prefs);
      final decoded = await engine2.decodeBytes(exported.bytes);
      await engine2.applyRestore(
        decoded,
        provider: BackupProviderType.localFile,
      );

      final restored = await db2.findShowByExternalKey(MediaSource.tmdb, '95396');
      expect(restored?.productionStatus, 'Returning Series');
    });
  });

  group('ShowsScreen UPCOMING & release-day reminder UI', () {
    testWidgets(
      'displays RETURNING & COMING SOON section, release date, and Turn On reminder banner',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        final shows = [
          makeTv(
            id: 1,
            title: 'Severance',
            status: ShowStatus.completed,
            productionStatus: 'Returning Series',
          ),
          makeTv(
            id: 2,
            title: 'New Fantasy',
            status: ShowStatus.wishlist,
            productionStatus: 'In Production',
            releaseDate: DateTime.now().add(const Duration(days: 10)),
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              libraryShowsProvider.overrideWith((ref) => Stream.value(shows)),
              allTrackedEpisodesProvider
                  .overrideWith((ref) => Stream.value(const [])),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const ShowsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap UPCOMING top tab
        await tester.tap(find.text('UPCOMING'));
        await tester.pumpAndSettle();

        expect(find.text('RETURNING & COMING SOON'), findsOneWidget);
        expect(find.text('Severance'), findsOneWidget);
        expect(find.text('New Fantasy'), findsOneWidget);
        expect(
          find.text('New season expected • Release date TBA'),
          findsOneWidget,
        );
        // Reminder prompt appears with 1-tap Turn On button when notifications are off
        expect(find.text('Turn On'), findsOneWidget);
      },
    );
  });
}
