import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/database_providers.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/core/updates/update_providers.dart';
import 'package:nextep/core/updates/whats_new_catalog.dart';
import 'package:nextep/core/updates/whats_new_provider.dart';
import 'package:nextep/features/profile/presentation/widgets/whats_new_modal.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

PackageInfo _fakePackageInfo(String version) {
  return PackageInfo(
    appName: 'NextEp',
    packageName: 'com.femag.nextep',
    version: version,
    buildNumber: '3',
  );
}

void main() {
  group('WhatsNewController', () {
    test('skips auto-popup on brand-new install and records version', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
          packageInfoProvider.overrideWith((ref) async => _fakePackageInfo('1.1.1')),
        ],
      );
      addTearDown(container.dispose);

      final pending =
          await container.read(whatsNewControllerProvider).checkPendingOnStartup();
      expect(pending, isNull);
      expect(
        prefs.getString(WhatsNewController.lastSeenVersionKey),
        '1.1.1',
      );
    });

    test('triggers once when upgrading from a previous seen version', () async {
      SharedPreferences.setMockInitialValues({
        WhatsNewController.lastSeenVersionKey: '1.1.0',
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          packageInfoProvider.overrideWith((ref) async => _fakePackageInfo('1.1.1')),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(whatsNewControllerProvider);
      final pending = await controller.checkPendingOnStartup();
      expect(pending, isNotNull);
      expect(pending!.installedVersion, '1.1.1');
      expect(pending.release.version, '1.1.1');

      await controller.markVersionSeen(pending.installedVersion);

      final secondCheck = await controller.checkPendingOnStartup();
      expect(secondCheck, isNull);
    });

    test('triggers once for existing users upgrading from pre-WhatsNew build',
        () async {
      SharedPreferences.setMockInitialValues({
        'theme_mode': 'dark',
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          packageInfoProvider.overrideWith((ref) async => _fakePackageInfo('1.1.1')),
        ],
      );
      addTearDown(container.dispose);

      final pending =
          await container.read(whatsNewControllerProvider).checkPendingOnStartup();
      expect(pending, isNotNull);
      expect(pending!.installedVersion, '1.1.1');
    });
  });

  group('WhatsNewModalCard', () {
    testWidgets('renders playful cinema-ticket modal and closes on CTA tap',
        (tester) async {
      var closed = false;
      final release = whatsNewForVersion('1.1.1');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: WhatsNewModalCard(
                      release: release,
                      displayVersion: '1.1.1',
                      onClose: () => closed = true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("WHAT'S NEW • v1.1.1"), findsOneWidget);
      expect(find.text(release.headline), findsOneWidget);
      expect(find.text(release.heroEmoji), findsOneWidget);
      expect(find.text('Favorites & Status Badges'), findsOneWidget);
      expect(find.text('Next Episode at a Glance'), findsOneWidget);

      await tester.tap(find.text("Awesome, let's explore! 🚀"));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    });
  });
}
