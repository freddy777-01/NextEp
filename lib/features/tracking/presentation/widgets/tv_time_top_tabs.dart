import 'package:flutter/material.dart';

import '../../../../core/metadata/tmdb/tmdb_image_config.dart';

/// Clean TV Time-inspired top tab bar supporting 2 or 3 evenly distributed tabs.
class TvTimeTopTabBar extends StatelessWidget implements PreferredSizeWidget {
  const TvTimeTopTabBar({
    required this.controller,
    required this.tabs,
    super.key,
  });

  final TabController controller;
  final List<String> tabs;

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border(
          bottom: BorderSide(color: colors.outline.withValues(alpha: 0.65)),
        ),
      ),
      child: TabBar(
        controller: controller,
        indicatorColor: colors.onSurface,
        indicatorWeight: 2.5,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: colors.onSurface,
        unselectedLabelColor: colors.onSurfaceVariant,
        labelStyle: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
        unselectedLabelStyle: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
        ),
        tabs: [for (final label in tabs) Tab(text: label)],
      ),
    );
  }
}

/// Compact rounded poster thumbnail used in list cards across Shows, Movies, and Calendar.
class MediaPosterThumb extends StatelessWidget {
  const MediaPosterThumb({
    required this.posterPath,
    this.width = 60,
    this.height = 90,
    this.fallbackIcon = Icons.movie_outlined,
    super.key,
  });

  final String? posterPath;
  final double width;
  final double height;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final url = TmdbImageConfig.posterUrl(posterPath, size: 'w185');

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: 0.5),
          border: Border.all(color: colors.outline),
          borderRadius: BorderRadius.circular(10),
        ),
        child: url != null
            ? Image.network(
                url,
                fit: BoxFit.cover,
                cacheWidth: 185,
                errorBuilder: (_, _, _) => Icon(
                  fallbackIcon,
                  color: colors.onSurfaceVariant,
                  size: 24,
                ),
              )
            : Icon(
                fallbackIcon,
                color: colors.onSurfaceVariant,
                size: 24,
              ),
      ),
    );
  }
}
