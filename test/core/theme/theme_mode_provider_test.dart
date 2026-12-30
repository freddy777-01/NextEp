import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/app_colors.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/core/theme/theme_mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppTheme', () {
    test('light theme matches Misty Seafoam & Pebble Gray tokens', () {
      final theme = AppTheme.light;
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme.primary, AppColors.lightPrimary);
      expect(
        theme.colorScheme.primaryContainer,
        AppColors.lightPrimaryContainer,
      );
      expect(theme.colorScheme.secondary, AppColors.lightSecondary);
      expect(theme.scaffoldBackgroundColor, AppColors.lightBackground);
      expect(theme.cardTheme.color, AppColors.lightSurface);
      expect(theme.colorScheme.onSurface, AppColors.lightText);
      expect(theme.colorScheme.onSurfaceVariant, AppColors.lightMuted);
      expect(theme.colorScheme.outline, AppColors.lightOutline);
    });

    test('dark theme matches Misty Seafoam & Pebble Gray tokens', () {
      final theme = AppTheme.dark;
      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.primary, AppColors.darkPrimary);
      expect(
        theme.colorScheme.primaryContainer,
        AppColors.darkPrimaryContainer,
      );
      expect(theme.colorScheme.secondary, AppColors.darkSecondary);
      expect(theme.scaffoldBackgroundColor, AppColors.darkBackground);
      expect(theme.cardTheme.color, AppColors.darkSurface);
      expect(theme.colorScheme.onSurface, AppColors.darkText);
      expect(theme.colorScheme.onSurfaceVariant, AppColors.darkMuted);
      expect(theme.colorScheme.outline, AppColors.darkOutline);
    });
  });

  group('ThemeModeController', () {
    test('defaults to ThemeMode.system when unset', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('persists selected ThemeMode across container restarts', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final first = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(first.dispose);

      await first.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
      expect(first.read(themeModeProvider), ThemeMode.dark);

      final second = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(second.dispose);

      expect(second.read(themeModeProvider), ThemeMode.dark);
    });
  });
}
