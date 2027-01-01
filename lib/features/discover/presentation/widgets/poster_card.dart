import 'package:flutter/material.dart';

import '../../../../core/database/tables/shows_table.dart';
import '../../../../core/metadata/models/media_models.dart';
import '../../../../core/metadata/tmdb/tmdb_image_config.dart';
import '../../../../core/widgets/nextep_motion.dart';
import '../../../../core/widgets/nextep_shimmer.dart';

/// Compact poster card used across Explore carousels, search/filter grids,
/// catalog feeds, and "More Like This" recommendations.
class PosterCard extends StatelessWidget {
  const PosterCard({
    required this.item,
    required this.onTap,
    this.isTracked = false,
    this.isFavorite = false,
    this.trackedStatus,
    this.width = 132,
    this.showMediaTypeBadge = false,
    this.showExactReleaseDate = false,
    super.key,
  });

  final MediaSummary item;
  final VoidCallback onTap;
  final bool isTracked;
  final bool isFavorite;
  final ShowStatus? trackedStatus;
  final double width;
  final bool showMediaTypeBadge;
  final bool showExactReleaseDate;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String? _subtitleText() {
    final date = item.releaseDate;
    if (date == null) return null;
    if (!showExactReleaseDate) return '${date.year}';
    final nowYear = DateTime.now().year;
    final m = _months[date.month - 1];
    if (date.year == nowYear) {
      return '$m ${date.day}';
    }
    return '$m ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final posterUrl = TmdbImageConfig.posterUrl(item.posterPath, size: 'w342');
    final rating = item.voteAverage;
    final showStatusBadge = trackedStatus != null || (isTracked && !isFavorite);

    return SizedBox(
      width: width,
      child: NextEpPressScale(
        pressedScale: 0.96,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final posterBox = Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.outline),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (posterUrl != null)
                      NextEpBouncingImage(
                        url: posterUrl,
                        fit: BoxFit.cover,
                        cacheWidth: 342,
                        bounceWhenCached: false,
                      )
                    else
                      _PosterPlaceholder(colors: colors),
                    if (showStatusBadge)
                      const Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 44,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x00182120),
                                Color(0xAA182120),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (rating != null && rating > 0)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: _OverlayPill(
                          background: const Color(0xCC182120),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: Color(0xFF9BC4BE),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  color: Color(0xFFEEF5F5),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (isFavorite)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: _OverlayPill(
                          background: colors.primaryContainer,
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 13,
                            color: colors.primary,
                          ),
                        ),
                      )
                    else if (showMediaTypeBadge)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: _OverlayPill(
                          background: const Color(0xCC182120),
                          child: Text(
                            item.mediaType == MediaType.movie ? 'MOVIE' : 'TV',
                            style: const TextStyle(
                              color: Color(0xFFEEF5F5),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                    if (trackedStatus != null)
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: _StatusBadgePill(
                            status: trackedStatus!,
                            colors: colors,
                          ),
                        ),
                      )
                    else if (isTracked && !isFavorite)
                      const Positioned(
                        left: 8,
                        bottom: 8,
                        child: _OverlayPill(
                          background: Color(0xD9182120),
                          child: Icon(
                            Icons.bookmark_added_rounded,
                            size: 12,
                            color: Color(0xFF9BC4BE),
                          ),
                        ),
                      ),
                  ],
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (constraints.hasBoundedHeight)
                    Expanded(child: posterBox)
                  else
                    AspectRatio(aspectRatio: 2 / 3, child: posterBox),
                  const SizedBox(height: 6),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  if (_subtitleText() case final subtitle?) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatusBadgePill extends StatelessWidget {
  const _StatusBadgePill({
    required this.status,
    required this.colors,
  });

  final ShowStatus status;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    final spec = switch (status) {
      ShowStatus.completed => (
          label: 'Watched',
          icon: Icons.check_rounded,
          bg: colors.primary,
          fg: colors.onPrimary,
          iconColor: colors.onPrimary,
        ),
      ShowStatus.watching => (
          label: 'Watching',
          icon: Icons.play_arrow_rounded,
          bg: const Color(0xDF182120),
          fg: const Color(0xFFEEF5F5),
          iconColor: const Color(0xFF9BC4BE),
        ),
      ShowStatus.wishlist => (
          label: 'Wishlist',
          icon: Icons.bookmark_rounded,
          bg: const Color(0xDF182120),
          fg: const Color(0xFFEEF5F5),
          iconColor: const Color(0xFF9BC4BE),
        ),
      ShowStatus.onHold => (
          label: 'On Hold',
          icon: Icons.pause_rounded,
          bg: const Color(0xE02B2418),
          fg: const Color(0xFFFFF4DC),
          iconColor: const Color(0xFFF4C46B),
        ),
      ShowStatus.dropped => (
          label: 'Dropped',
          icon: Icons.close_rounded,
          bg: const Color(0xE02E1C1C),
          fg: const Color(0xFFFFE5E5),
          iconColor: const Color(0xFFF08A8A),
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: spec.bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(spec.icon, size: 12, color: spec.iconColor),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              spec.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: spec.fg,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterPlaceholder extends StatelessWidget {
  const _PosterPlaceholder({required this.colors});

  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: colors.primaryContainer.withValues(alpha: 0.45),
      child: Center(
        child: Icon(
          Icons.movie_outlined,
          color: colors.onSurfaceVariant,
          size: 32,
        ),
      ),
    );
  }
}

class _OverlayPill extends StatelessWidget {
  const _OverlayPill({
    required this.background,
    required this.child,
  });

  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: child,
    );
  }
}
