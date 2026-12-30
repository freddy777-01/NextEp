import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/backup/backup_providers.dart';
import 'package:nextep/core/config/app_config.dart';
import 'package:nextep/core/config/app_flavor.dart';
import 'package:nextep/core/metadata/metadata_providers.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/features/profile/presentation/profile_screen.dart';
import 'package:nextep/features/tracking/data/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> pumpProfile(
    WidgetTester tester, {
    required AppConfig config,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appConfigProvider.overrideWithValue(config),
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
  }

  testWidgets('hides Environment section for prod flavor', (tester) async {
    await pumpProfile(
      tester,
      config: const AppConfig(
        flavor: AppFlavor.prod,
        tmdbApiKey: 'key',
        tmdbReadAccessToken: '',
        tvdbApiKey: '',
        dropboxAppKey: '',
      ),
    );

    await tester.scrollUntilVisible(
      find.text('About & Attributions'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('ENVIRONMENT'), findsNothing);
    expect(find.text('Build Flavor'), findsNothing);
    expect(find.text('Local .nextep Backup'), findsOneWidget);
    expect(find.text('Google Drive (appDataFolder)'), findsOneWidget);
    expect(find.text('Dropbox (App Folder)'), findsOneWidget);
  });

  testWidgets(
      'shows Environment section in debug dev flavor and opens Local backup sheet',
      (tester) async {
    await pumpProfile(
      tester,
      config: const AppConfig(
        flavor: AppFlavor.dev,
        tmdbApiKey: 'key',
        tmdbReadAccessToken: '',
        tvdbApiKey: '',
        dropboxAppKey: '',
      ),
    );

    await tester.scrollUntilVisible(
      find.text('About & Attributions'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('ENVIRONMENT'), findsOneWidget);
    expect(find.text('Build Flavor'), findsOneWidget);
    expect(find.text('Development'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Local .nextep Backup'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Local .nextep Backup'));
    await tester.pumpAndSettle();

    expect(find.text('Encrypt Backup with Passphrase'), findsOneWidget);
    expect(find.text('Export .nextep'), findsOneWidget);
    expect(find.text('Import .nextep'), findsOneWidget);
  });
}
