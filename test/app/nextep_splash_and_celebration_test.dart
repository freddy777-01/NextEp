import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/app/widgets/nextep_splash_overlay.dart';
import 'package:nextep/core/celebrations/celebration_preferences.dart';
import 'package:nextep/core/celebrations/celebration_sound_service.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/core/widgets/celebration_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('NextEpSplashOverlay', () {
    testWidgets('shows brand & handwriting tagline and dismisses on tap',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const NextEpSplashOverlay(
            child: Scaffold(body: Center(child: Text('Home Content'))),
          ),
        ),
      );

      // Mid-animation frame
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('NextEp'), findsOneWidget);
      expect(find.text('BY FEMAG'), findsOneWidget);
      expect(find.text(NextEpSplashOverlay.tagline), findsOneWidget);

      // Tap anywhere to skip splash immediately
      await tester.tap(find.text('NextEp'));
      await tester.pump();
      expect(find.text('Home Content'), findsOneWidget);
      expect(find.text(NextEpSplashOverlay.tagline), findsNothing);
    });

    testWidgets('auto-dismisses after animation finishes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: const NextEpSplashOverlay(
            startDelay: Duration.zero,
            totalDuration: Duration(milliseconds: 600),
            child: Scaffold(body: Center(child: Text('App Ready'))),
          ),
        ),
      );

      // Kick off post-frame callback, then advance through the 600ms splash.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(NextEpSplashOverlay.tagline), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(find.text(NextEpSplashOverlay.tagline), findsNothing);
      expect(find.text('App Ready'), findsOneWidget);
    });
  });

  group('CelebrationOverlay & Preferences', () {
    testWidgets('mounts standard and grand confetti bursts and cleans up',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  ElevatedButton(
                    onPressed: () => CelebrationOverlay.show(
                      context,
                      intensity: CelebrationIntensity.standard,
                    ),
                    child: const Text('Standard'),
                  ),
                  ElevatedButton(
                    onPressed: () => CelebrationOverlay.show(
                      context,
                      intensity: CelebrationIntensity.grand,
                    ),
                    child: const Text('Grand'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Standard'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Grand'));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      // No exceptions or lingering animations.
      expect(find.text('Standard'), findsOneWidget);
    });

    test('CelebrationSettingsController persists confetti & sound toggles',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final c1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c1.dispose);

      expect(c1.read(celebrationSettingsProvider).confettiEnabled, isTrue);
      expect(c1.read(celebrationSettingsProvider).soundEnabled, isTrue);

      await c1
          .read(celebrationSettingsProvider.notifier)
          .setSoundEnabled(false);

      final c2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c2.dispose);

      expect(c2.read(celebrationSettingsProvider).confettiEnabled, isTrue);
      expect(c2.read(celebrationSettingsProvider).soundEnabled, isFalse);
    });

    test('CelebrationSoundService.buildAudioContext succeeds without assertion',
        () {
      final ctx = CelebrationSoundService.buildAudioContext();
      expect(ctx.android.audioFocus, isNotNull);
      expect(ctx.iOS.category, isNotNull);
    });
  });
}
