import 'package:flutter/material.dart';

import '../../../../core/database/tables/shows_table.dart';
import '../../../../core/widgets/nextep_motion.dart';
import '../../data/favorite_nudge_provider.dart';
import 'tv_time_top_tabs.dart';

/// Built-in, zero-setup gentle spotlight card reminding users about a favorited
/// movie or TV show they haven't watched or finished yet.
class FavoriteNudgeCard extends StatelessWidget {
  const FavoriteNudgeCard({
    required this.nudge,
    required this.onOpen,
    required this.onDismiss,
    this.onMarkWatched,
    super.key,
  });

  final FavoriteNudgeItem nudge;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;
  final VoidCallback? onMarkWatched;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isNew = nudge.reason == FavoriteNudgeReason.newlyReleased;

    return NextEpFadeSlideIn(
      child: Card(
        color: colors.primaryContainer.withValues(alpha: 0.5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.favorite_rounded,
                    size: 16,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isNew
                          ? 'OUT NOW • YOUR FAVORITE'
                          : 'WAITING IN YOUR FAVORITES',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remind me later',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: onDismiss,
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  MediaPosterThumb(
                    posterPath: nudge.show.posterPath,
                    width: 48,
                    height: 72,
                    fallbackIcon: nudge.show.mediaType == MediaType.movie
                        ? Icons.local_movies_outlined
                        : Icons.tv_outlined,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nudge.show.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          nudge.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                              onPressed: onOpen,
                              child: const Text('Open'),
                            ),
                            if (onMarkWatched != null)
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: onMarkWatched,
                                icon: const Icon(Icons.check_rounded, size: 16),
                                label: const Text('Watched'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
