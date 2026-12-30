import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/backup/backup_providers.dart';
import 'package:nextep/core/database/app_database.dart';
import 'package:nextep/core/database/tables/shows_table.dart';
import 'package:nextep/core/metadata/metadata_providers.dart';
import 'package:nextep/core/notifications/notification_preferences.dart';
import 'package:nextep/core/notifications/notification_providers.dart';
import 'package:nextep/core/notifications/notification_service.dart';
import 'package:nextep/core/notifications/reminder_planner.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/features/profile/presentation/profile_screen.dart';
import 'package:nextep/features/tracking/data/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotificationService extends NotificationService {
  int permissionRequests = 0;
  int testNotificationsSent = 0;
  String? lastTestBody;
  List<ScheduledReminder> lastSynced = const [];

  @override
  Future<bool> requestPermissions() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<void> syncReminders(List<ScheduledReminder> reminders) async {
    lastSynced = reminders;
  }

  @override
  Future<void> sendTestNotification({
    String? customTitle,
    String? customBody,
  }) async {
    testNotificationsSent++;
    lastTestBody = customBody;
  }
}

void main() {
  testWidgets(
      'Profile granular notification switches toggle independently, persist, update counts, and fire test alert',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final fakeService = _FakeNotificationService();
    final upcomingMovie = Show(
      localId: 1,
      source: MediaSource.tmdb,
      externalId: '999',
      mediaType: MediaType.movie,
      title: 'Upcoming Sci-Fi',
      overview: '',
      posterPath: null,
      backdropPath: null,
      releaseDate: DateTime.now().add(const Duration(days: 10)),
      voteAverage: 8.1,
      voteCount: 200,
      isFavorite: false,
      genreIds: '878',
      status: ShowStatus.watching,
      lastSyncedAt: DateTime.now(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          notificationServiceProvider.overrideWithValue(fakeService),
          libraryShowsProvider
              .overrideWith((ref) => Stream.value([upcomingMovie])),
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

    // Scroll to Notifications section in Profile.
    await tester.scrollUntilVisible(
      find.text('Local Release Notifications'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Granular toggles are hidden while master switch is off.
    expect(find.text('TV Episodes • 1 Day Before'), findsNothing);
    expect(find.text('Movies • 1 Week Before'), findsNothing);

    // Enable master toggle -> requests permission & reveals all 6 granular switches.
    await tester.tap(find.text('Local Release Notifications'));
    await tester.pumpAndSettle();

    expect(fakeService.permissionRequests, 1);
    expect(find.text('TV Episodes • 1 Day Before'), findsOneWidget);
    expect(find.text('TV Episodes • Airs Today'), findsOneWidget);
    // 10-day upcoming movie schedules 3 movie alerts (1-week, 1-day, out-today).
    expect(find.textContaining('3 scheduled (3 Movie)'), findsOneWidget);

    // Scroll to Movies • 1 Week Before and disable it -> drops to 2 Movie alerts.
    await tester.scrollUntilVisible(
      find.text('Movies • 1 Week Before'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Movies • 1 Week Before'));
    await tester.pumpAndSettle();

    // Enable Weekly Watch List Digest.
    await tester.scrollUntilVisible(
      find.text('Weekly Watch List Digest'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Weekly Watch List Digest'));
    await tester.pumpAndSettle();

    // Scroll to Send Test Notification and tap it.
    await tester.scrollUntilVisible(
      find.text('Send Test Notification'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Send Test Notification'));
    await tester.pumpAndSettle();

    expect(fakeService.testNotificationsSent, 1);
    expect(fakeService.lastTestBody, contains('Weekly digest'));
    expect(fakeService.lastTestBody, isNot(contains('Movies 1-week before')));
    expect(
      prefs.getString(NotificationSettingsController.storageKey),
      isNotNull,
    );

    // Advance past toast auto-dismiss timer cleanly.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });
}
