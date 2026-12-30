import 'package:flutter/material.dart';

import '../../../../core/database/tables/shows_table.dart';
import '../../../../core/metadata/models/media_models.dart';
import '../../../../core/metadata/tmdb/tmdb_image_config.dart';
import '../../../../core/widgets/nextep_motion.dart';
import '../../../../core/widgets/nextep_shimmer.dart';

/// Compact poster card used in Discover carousels and search grids.
class PosterCard extends StatelessWidget {
  const PosterCard({
    required this.item,
    required this.onTap,
    this.isTracked = false,
    this.isFavorite = false,
    this.width = 132,
    this.showMediaTypeBadge = false,
    this.showExactReleaseDate = false,
    super.key,
  });

  final MediaSummary item;
  final VoidCallback onTap;
  final bool isTracked;
  final bool isFavorite;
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
                  if (isTracked)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: _OverlayPill(
                        background: colors.primaryContainer,
                        child: Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.bookmark_added_rounded,
                          size: 13,
                          color: colors.onPrimaryContainer,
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
