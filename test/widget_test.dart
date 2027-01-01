import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/app/app.dart';
import 'package:nextep/core/backup/backup_providers.dart';
import 'package:nextep/core/metadata/metadata_providers.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/theme_mode_provider.dart';
import 'package:nextep/features/tracking/data/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'navigates 5 TV Time-inspired tabs, switches persisted theme in Profile, and opens About',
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
        child: const NextEpApp(showSplash: false),
      ),
    );
    await tester.pumpAndSettle();

    // Starts on Shows tab with WATCHING | WISHLIST | UPCOMING top tabs.
    expect(find.text('Shows'), findsWidgets);
    expect(find.text('WATCHING'), findsOneWidget);
    expect(find.text('WISHLIST'), findsOneWidget);
    expect(find.text('UPCOMING'), findsOneWidget);

    // Switch to Movies tab with WISHLIST | WATCHED | UPCOMING top tabs.
    await tester.tap(find.text('Movies'));
    await tester.pumpAndSettle();
    expect(find.text('WISHLIST'), findsOneWidget);
    expect(find.text('WATCHED'), findsOneWidget);
    expect(find.text('UPCOMING'), findsOneWidget);

    // Switch to Calendar tab.
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('No upcoming air dates'), findsOneWidget);

    // Switch to Profile tab (which hosts stats + settings).
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('My NextEp'), findsOneWidget);

    // Scroll to Dark theme option and switch to Dark.
    await tester.scrollUntilVisible(
      find.text('Dark'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);
    expect(prefs.getString(ThemeModeController.storageKey), 'dark');

    // Open About & Attributions screen and confirm required TMDB notice.
    await tester.scrollUntilVisible(
      find.text('About & Attributions'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('About & Attributions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('About & Attributions'));
    await tester.pumpAndSettle();

    expect(find.text('The Movie Database (TMDB)'), findsOneWidget);
    expect(
      find.textContaining('not endorsed or certified by TMDB'),
      findsOneWidget,
    );

    // Persistent bottom navigation bar remains accessible on sub-screens and
    // jumps straight back to any main tab in 1 tap.
    expect(find.text('Shows'), findsOneWidget);
    await tester.tap(find.text('Shows'));
    await tester.pumpAndSettle();
    expect(find.text('WATCHING'), findsOneWidget);
    expect(find.text('The Movie Database (TMDB)'), findsNothing);
  });

  testWidgets(
    'switching tabs from Explore search dismisses focus so Profile never opens keyboard',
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
          child: const NextEpApp(showSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Explore and focus the search TextField.
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.hasPrimaryFocus, isTrue);
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextField>(),
        isNotNull,
      );

      // Switch to Profile: hidden Explore TextField must lose focus.
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextField>(),
        isNull,
      );
    },
  );
}
