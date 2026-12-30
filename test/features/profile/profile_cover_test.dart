import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/backup/backup_providers.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/metadata_providers.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/features/profile/data/profile_cover_provider.dart';
import 'package:nextep/features/profile/presentation/profile_screen.dart';
import 'package:nextep/features/tracking/data/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 30, 12);

  Show makeShow({
    required int id,
    required String title,
    bool isFavorite = false,
    String? backdropPath,
  }) {
    return Show(
      localId: id,
      source: MediaSource.tmdb,
      externalId: 'ext_$id',
      mediaType: MediaType.movie,
      title: title,
      overview: '',
      posterPath: '/poster_$id.jpg',
      backdropPath: backdropPath,
      releaseDate: DateTime(2024, 5, 1),
      voteAverage: 8.5,
      voteCount: 500,
      isFavorite: isFavorite,
      genreIds: '878',
      status: ShowStatus.completed,
      lastSyncedAt: now,
    );
  }

  group('resolveProfileCover & ProfileCoverController', () {
    test('autoFavorites selects a favorited movie backdrop and ignores non-favorites',
        () {
      final shows = [
        makeShow(
          id: 1,
          title: 'Non-Favorite',
          isFavorite: false,
          backdropPath: '/bg1.jpg',
        ),
        makeShow(
          id: 2,
          title: 'Spider-Verse',
          isFavorite: true,
          backdropPath: '/bg_spider.jpg',
        ),
      ];

      final resolved = resolveProfileCover(
        settings: const ProfileCoverSettings(
          mode: ProfileCoverMode.autoFavorites,
        ),
        libraryShows: shows,
        now: now,
      );
      expect(resolved, isNotNull);
      expect(resolved!.title, 'Spider-Verse');
      expect(resolved.backdropPath, '/bg_spider.jpg');
      expect(resolved.isAuto, isTrue);
    });

    test('persists custom cover, minimal mode, and display name', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final c1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c1.dispose);

      final ctrl = c1.read(profileCoverSettingsProvider.notifier);
      await ctrl.setDisplayName('Freddy');
      await ctrl.setCustomCover(
        title: 'Dune',
        backdropPath: '/dune_bg.jpg',
        posterPath: '/dune_p.jpg',
      );

      final c2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c2.dispose);

      final loaded = c2.read(profileCoverSettingsProvider);
      expect(loaded.displayName, 'Freddy');
      expect(loaded.mode, ProfileCoverMode.custom);
      expect(loaded.customTitle, 'Dune');
      expect(loaded.customBackdropPath, '/dune_bg.jpg');

      await c2.read(profileCoverSettingsProvider.notifier).setMinimalCanvas();
      expect(
        resolveProfileCover(
          settings: c2.read(profileCoverSettingsProvider),
          libraryShows: [
            makeShow(
              id: 2,
              title: 'Spider-Verse',
              isFavorite: true,
              backdropPath: '/bg.jpg',
            ),
          ],
          now: now,
        ),
        isNull,
      );
    });
  });

  group('ProfileScreen hero cover picker UI', () {
    testWidgets('opens Cover Picker sheet and applies Minimal Seafoam mode',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            libraryShowsProvider.overrideWith((ref) => Stream.value(const [])),
            allTrackedEpisodesProvider
                .overrideWith((ref) => Stream.value(const [])),
            backupStatesProvider.overrideWith((ref) => Stream.value(const {})),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My NextEp'), findsOneWidget);
      expect(find.text('Edit Cover'), findsOneWidget);

      await tester.tap(find.text('Edit Cover'));
      await tester.pumpAndSettle();

      expect(find.text('Customize Profile'), findsOneWidget);
      expect(find.text('Auto: Favorites'), findsOneWidget);
      expect(find.text('Minimal Seafoam'), findsOneWidget);

      await tester.tap(find.text('Minimal Seafoam'));
      await tester.pumpAndSettle();

      // Advance past toast auto-dismiss timer cleanly.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });
  });
}
