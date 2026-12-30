import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/tracking/data/tracking_providers.dart';
import '../database/app_database.dart';
import '../metadata/metadata_providers.dart';
import 'notification_preferences.dart';
import 'notification_service.dart';
import 'reminder_planner.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// Reactive list of upcoming local notifications planned from the local Watch List.
final plannedRemindersProvider = Provider<List<ScheduledReminder>>((ref) {
  final settings = ref.watch(notificationSettingsProvider);
  if (!settings.enabled) return const [];

  final shows = ref.watch(libraryShowsProvider).value ?? const <Show>[];
  final episodes =
      ref.watch(allTrackedEpisodesProvider).value ?? const <Episode>[];

  return planUpcomingReminders(
    shows: shows,
    episodes: episodes,
    settings: settings,
    now: DateTime.now(),
  );
});

/// Keeps OS-scheduled local notifications synchronized whenever the Watch List,
/// episode progress, or reminder preferences change.
final reminderSyncProvider = Provider<void>((ref) {
  final service = ref.watch(notificationServiceProvider);
  final reminders = ref.watch(plannedRemindersProvider);
  unawaited(service.syncReminders(reminders));
});
