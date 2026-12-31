import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/tables/shows_table.dart';
import '../../../../core/notifications/notification_preferences.dart';
import '../../../../core/notifications/notification_providers.dart';
import '../../../../core/widgets/nextep_toast.dart';

/// Compact Misty Seafoam release-day reminder banner for `Shows → UPCOMING`,
/// `Movies → UPCOMING`, and upcoming title detail cards.
///
/// - When release-day reminders are enabled, confirms alerts are active.
/// - When disabled, lets users enable release-day notifications in 1 tap.
class ReleaseReminderBanner extends ConsumerWidget {
  const ReleaseReminderBanner({
    required this.mediaType,
    this.compact = false,
    super.key,
  });

  final MediaType mediaType;
  final bool compact;

  bool _isReleaseDayActive(NotificationSettings settings) {
    if (!settings.enabled) return false;
    return mediaType == MediaType.tv
        ? settings.tvEpisodeReleaseDay
        : settings.movieReleaseDay;
  }

  Future<void> _enableReleaseReminders(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final granted =
        await ref.read(notificationServiceProvider).requestPermissions();
    final ctrl = ref.read(notificationSettingsProvider.notifier);
    await ctrl.setEnabled(true);
    if (mediaType == MediaType.tv) {
      await ctrl.setTvEpisodeReleaseDay(true);
    } else {
      await ctrl.setMovieReleaseDay(true);
    }
    if (!context.mounted) return;
    NextEpToast.show(
      context,
      message: granted
          ? 'Release-day reminders turned on!'
          : 'Reminders enabled — allow notifications in Android Settings to receive alerts',
      icon: Icons.notifications_active_rounded,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final settings = ref.watch(notificationSettingsProvider);
    final isActive = _isReleaseDayActive(settings);

    if (isActive) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 8 : 10,
        ),
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: 0.48),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.notifications_active_outlined,
              size: 18,
              color: colors.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                mediaType == MediaType.tv
                    ? 'Release-day reminders are on — we\'ll notify you when new episodes drop.'
                    : 'Release-day reminders are on — we\'ll notify you on premiere day.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.notifications_none_rounded,
            size: 19,
            color: colors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mediaType == MediaType.tv
                  ? 'Get a reminder on the day new episodes or seasons release.'
                  : 'Get a reminder on the day this movie releases.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: () => _enableReleaseReminders(context, ref),
            child: const Text('Turn On'),
          ),
        ],
      ),
    );
  }
}
