import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/app/app.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/theme_mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('navigates between tabs and switches persisted theme mode', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const NextEpApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Starts on Up Next tab.
    expect(find.text('Up Next'), findsWidgets);

    // Switch to Settings tab.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Theme Mode'), findsOneWidget);

    // Select Dark mode and verify MaterialApp updates and persists.
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);
    expect(prefs.getString(ThemeModeController.storageKey), 'dark');
  });
}
