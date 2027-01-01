import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/celebrations/celebration_sound_service.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/widgets/nextep_motion.dart';
import '../../../core/widgets/nextep_toast.dart';
import '../../tracking/data/favorite_nudge_provider.dart';
import '../../tracking/data/tracking_providers.dart';
import '../../tracking/presentation/widgets/favorite_nudge_card.dart';
import '../../tracking/presentation/widgets/release_reminder_banner.dart';
import '../../tracking/presentation/widgets/tv_time_top_tabs.dart';

enum _WishlistSubFilter {
  all('All Queue'),
  ready('Ready to Watch'),
  favorites('Favorites');

  const _WishlistSubFilter(this.label);
  final String label;
}

/// Movies tab with 3 clear top tabs: `WISHLIST` | `WATCHED` | `UPCOMING`.
class MoviesScreen extends ConsumerStatefulWidget {
  const MoviesScreen({super.key});

  @override
  ConsumerState<MoviesScreen> createState() => _MoviesScreenState();
}

class _MoviesScreenState extends ConsumerState<MoviesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  _WishlistSubFilter _wishlistFilter = _WishlistSubFilter.all;
  bool _watchedFavoritesOnly = false;
  bool _showSearch = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleMovieWatched(Show movie) async {
    final repo = ref.read(metadataRepositoryProvider);
    final previous = movie.status;
    final next = movie.status == ShowStatus.completed
        ? ShowStatus.wishlist
        : ShowStatus.completed;

    await repo.updateStatus(movie.localId, next);
    if (!mounted) return;

    if (next == ShowStatus.completed) {
      triggerCelebration(
        context,
        ref,
        intensity: CelebrationIntensity.standard,
      );
    }

    NextEpToast.show(
      context,
      message: next == ShowStatus.completed
          ? 'Marked "${movie.title}" watched'
          : 'Moved "${movie.title}" back to Wishlist',
      icon: next == ShowStatus.completed
          ? Icons.celebration_rounded
          : Icons.undo_rounded,
      actionLabel: 'Undo',
      onAction: () => repo.updateStatus(movie.localId, previous),
    );
  }

  Future<void> _toggleFavorite(Show movie) async {
    final nextFav = !movie.isFavorite;
    await ref
        .read(metadataRepositoryProvider)
        .setFavorite(movie.localId, isFavorite: nextFav);
    final showKey =
        '${movie.source.storageKey}:${movie.mediaType.storageKey}:${movie.externalId}';
    final nudgeCtrl = ref.read(favoriteNudgeControllerProvider.notifier);
    if (nextFav) {
      await nudgeCtrl.recordFavorited(showKey);
    } else {
      await nudgeCtrl.clearFavorited(showKey);
    }
  }

  void _openDetail(Show movie) {
    context.push(
      AppRoutes.mediaDetailPath(
        mediaType: MediaType.movie,
        externalId: movie.externalId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final moviesAsync = ref.watch(trackedMoviesProvider);
    final movieNudge = ref.watch(activeFavoriteNudgeProvider(MediaType.movie));

    return Scaffold(
      appBar: AppBar(
        title: _showSearch
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Filter your movies...',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (value) =>
                    setState(() => _searchQuery = value.trim().toLowerCase()),
              )
            : const Text('Movies'),
        actions: [
          IconButton(
            tooltip: _showSearch ? 'Close filter' : 'Filter movies',
            icon: Icon(_showSearch ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () {
              setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch) {
                  _searchController.clear();
                  _searchQuery = '';
                }
              });
            },
          ),
        ],
        bottom: TvTimeTopTabBar(
          controller: _tabController,
          tabs: const ['WISHLIST', 'WATCHED', 'UPCOMING'],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _MoviesWishlistTab(
            moviesAsync: moviesAsync,
            filter: _wishlistFilter,
            searchQuery: _searchQuery,
            nudge: movieNudge,
            onFilterChanged: (f) => setState(() => _wishlistFilter = f),
            onDismissNudge: () => ref
                .read(favoriteNudgeControllerProvider.notifier)
                .snooze(MediaType.movie),
            onToggleWatched: _toggleMovieWatched,
            onToggleFavorite: _toggleFavorite,
            onOpenDetail: _openDetail,
            onExplore: () => context.go(AppRoutes.explore),
          ),
          _MoviesWatchedTab(
            moviesAsync: moviesAsync,
            favoritesOnly: _watchedFavoritesOnly,
            searchQuery: _searchQuery,
            onFavoritesOnlyChanged: (v) =>
                setState(() => _watchedFavoritesOnly = v),
            onToggleWatched: _toggleMovieWatched,
            onToggleFavorite: _toggleFavorite,
            onOpenDetail: _openDetail,
            onExplore: () => context.go(AppRoutes.explore),
          ),
          _MoviesUpcomingTab(
            moviesAsync: moviesAsync,
            searchQuery: _searchQuery,
            onOpenMovieId: (externalId) => context.push(
              AppRoutes.mediaDetailPath(
                mediaType: MediaType.movie,
                externalId: externalId,
              ),
            ),
            onExplore: () => context.go(AppRoutes.explore),
          ),
        ],
      ),
    );
  }
}

class _MoviesWishlistTab extends StatelessWidget {
  const _MoviesWishlistTab({
    required this.moviesAsync,
    required this.filter,
    required this.searchQuery,
    required this.nudge,
    required this.onFilterChanged,
    required this.onDismissNudge,
    required this.onToggleWatched,
    required this.onToggleFavorite,
    required this.onOpenDetail,
    required this.onExplore,
  });

  final AsyncValue<List<Show>> moviesAsync;
  final _WishlistSubFilter filter;
  final String searchQuery;
  final FavoriteNudgeItem? nudge;
  final ValueChanged<_WishlistSubFilter> onFilterChanged;
  final VoidCallback onDismissNudge;
  final Future<void> Function(Show movie) onToggleWatched;
  final Future<void> Function(Show movie) onToggleFavorite;
  final ValueChanged<Show> onOpenDetail;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return moviesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading movies: $err')),
      data: (allMovies) {
        final now = DateTime.now();
        final queueMovies = allMovies.where((m) {
          return m.status != ShowStatus.completed &&
              m.status != ShowStatus.dropped;
        }).toList()
          ..sort((a, b) {
            final aUnreleased = isMovieUnreleased(a, now: now);
            final bUnreleased = isMovieUnreleased(b, now: now);
            if (aUnreleased != bUnreleased) return aUnreleased ? 1 : -1;
            if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });

        if (queueMovies.isEmpty) {
          return _MoviesEmptyState(
            icon: Icons.bookmark_border_rounded,
            title: 'Your movie wishlist is empty',
            subtitle:
                'Add released or upcoming movies from Explore to build your queue — ready-to-watch and upcoming titles stay organized here.',
            actionLabel: 'Explore Movies',
            onAction: onExplore,
          );
        }

        final filtered = queueMovies.where((movie) {
          if (searchQuery.isNotEmpty &&
              !movie.title.toLowerCase().contains(searchQuery)) {
            return false;
          }
          return switch (filter) {
            _WishlistSubFilter.all => true,
            _WishlistSubFilter.ready => !isMovieUnreleased(movie, now: now),
            _WishlistSubFilter.favorites => movie.isFavorite,
          };
        }).toList();

        final showNudge = nudge != null && searchQuery.isEmpty;

        return Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemCount: _WishlistSubFilter.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final candidate = _WishlistSubFilter.values[index];
                  return ChoiceChip(
                    label: Text(candidate.label),
                    selected: candidate == filter,
                    onSelected: (_) => onFilterChanged(candidate),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                  );
                },
              ),
            ),
            Expanded(
              child: filtered.isEmpty && !showNudge
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No wishlist movies match this filter.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        4,
                        16,
                        28 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: filtered.length + (showNudge ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        if (showNudge && index == 0) {
                          return FavoriteNudgeCard(
                            nudge: nudge!,
                            onOpen: () => onOpenDetail(nudge!.show),
                            onMarkWatched: () =>
                                onToggleWatched(nudge!.show),
                            onDismiss: onDismissNudge,
                          );
                        }
                        final movie =
                            filtered[index - (showNudge ? 1 : 0)];
                        final unreleased = isMovieUnreleased(movie, now: now);
                        return _MovieListCard(
                          movie: movie,
                          watched: false,
                          unreleased: unreleased,
                          onTap: () => onOpenDetail(movie),
                          onToggleFavorite: () => onToggleFavorite(movie),
                          onToggleWatched: unreleased
                              ? null
                              : () => onToggleWatched(movie),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _MoviesWatchedTab extends StatelessWidget {
  const _MoviesWatchedTab({
    required this.moviesAsync,
    required this.favoritesOnly,
    required this.searchQuery,
    required this.onFavoritesOnlyChanged,
    required this.onToggleWatched,
    required this.onToggleFavorite,
    required this.onOpenDetail,
    required this.onExplore,
  });

  final AsyncValue<List<Show>> moviesAsync;
  final bool favoritesOnly;
  final String searchQuery;
  final ValueChanged<bool> onFavoritesOnlyChanged;
  final Future<void> Function(Show movie) onToggleWatched;
  final Future<void> Function(Show movie) onToggleFavorite;
  final ValueChanged<Show> onOpenDetail;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return moviesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading movies: $err')),
      data: (allMovies) {
        final watched = allMovies
            .where((m) => m.status == ShowStatus.completed)
            .toList()
          ..sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          );

        if (watched.isEmpty) {
          return _MoviesEmptyState(
            icon: Icons.check_circle_outline_rounded,
            title: 'No watched movies yet',
            subtitle:
                'Tap "Mark Watched" on any movie detail page or check off movies from your Wishlist to track what you have seen.',
            actionLabel: 'Explore Movies',
            onAction: onExplore,
          );
        }

        final filtered = watched.where((movie) {
          if (searchQuery.isNotEmpty &&
              !movie.title.toLowerCase().contains(searchQuery)) {
            return false;
          }
          if (favoritesOnly && !movie.isFavorite) return false;
          return true;
        }).toList();

        return Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                children: [
                  ChoiceChip(
                    label: Text('All Watched (${watched.length})'),
                    selected: !favoritesOnly,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => onFavoritesOnlyChanged(false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Favorites'),
                    selected: favoritesOnly,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => onFavoritesOnlyChanged(true),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No watched movies match this filter.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        4,
                        16,
                        28 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final movie = filtered[index];
                        return _MovieListCard(
                          movie: movie,
                          watched: true,
                          unreleased: false,
                          onTap: () => onOpenDetail(movie),
                          onToggleFavorite: () => onToggleFavorite(movie),
                          onToggleWatched: () => onToggleWatched(movie),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _MoviesUpcomingTab extends StatelessWidget {
  const _MoviesUpcomingTab({
    required this.moviesAsync,
    required this.searchQuery,
    required this.onOpenMovieId,
    required this.onExplore,
  });

  final AsyncValue<List<Show>> moviesAsync;
  final String searchQuery;
  final ValueChanged<String> onOpenMovieId;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return moviesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading movies: $err')),
      data: (allMovies) {
        final now = DateTime.now();
        final upcomingTracked = allMovies.where((movie) {
          if (movie.status == ShowStatus.completed ||
              movie.status == ShowStatus.dropped) {
            return false;
          }
          if (searchQuery.isNotEmpty &&
              !movie.title.toLowerCase().contains(searchQuery)) {
            return false;
          }
          return isMovieUnreleased(movie, now: now);
        }).toList()
          ..sort((a, b) => a.releaseDate!.compareTo(b.releaseDate!));

        if (upcomingTracked.isEmpty) {
          return _MoviesEmptyState(
            icon: Icons.event_outlined,
            title: 'No upcoming wishlist movies',
            subtitle:
                'Add unreleased movies to your Wishlist from Explore. They stay here until release day, and stay queued in your Wishlist too.',
            actionLabel: 'Browse Upcoming Movies',
            onAction: onExplore,
          );
        }

        final groups = computeCalendarGroups(
          shows: upcomingTracked,
          episodes: const [],
          now: now,
          includeTv: false,
          includeMovies: true,
        );

        return ListView.builder(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: groups.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: ReleaseReminderBanner(mediaType: MediaType.movie),
              );
            }
            final group = groups[index - 1];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    left: 4,
                    top: index == 1 ? 0 : 14,
                    bottom: 8,
                  ),
                  child: Text(
                    _formatDateHeader(group.day),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                for (final entry in group.entries) ...[
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onOpenMovieId(entry.show.externalId),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            MediaPosterThumb(
                              posterPath: entry.show.posterPath,
                              width: 48,
                              height: 72,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.primaryContainer,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          formatReleaseCountdown(
                                            entry.date,
                                            now: now,
                                          ),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: colors.onPrimaryContainer,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        formatExactReleaseDate(
                                          entry.date,
                                          now: now,
                                        ),
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                      ),
                                      if (entry.show.isFavorite) ...[
                                        const Spacer(),
                                        Icon(
                                          Icons.favorite_rounded,
                                          size: 15,
                                          color: colors.primary,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    entry.show.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'In your Wishlist • Releases ${_formatShortDate(entry.date)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: colors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _MovieListCard extends StatelessWidget {
  const _MovieListCard({
    required this.movie,
    required this.watched,
    required this.unreleased,
    required this.onTap,
    required this.onToggleFavorite,
    this.onToggleWatched,
  });

  final Show movie;
  final bool watched;
  final bool unreleased;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onToggleWatched;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final badgeLabel = watched
        ? 'WATCHED'
        : unreleased && movie.releaseDate != null
            ? 'RELEASES ${_formatShortDate(movie.releaseDate!.toLocal()).toUpperCase()}'
            : 'WISHLIST';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              MediaPosterThumb(posterPath: movie.posterPath),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movie.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (movie.releaseDate != null)
                          Text(
                            '${movie.releaseDate!.year}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        if (movie.voteAverage != null &&
                            movie.voteAverage! > 0) ...[
                          if (movie.releaseDate != null)
                            Text(
                              ' • ',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            movie.voteAverage!.toStringAsFixed(1),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              NextEpPressScale(
                pressedScale: 0.88,
                enableHaptic: true,
                child: IconButton(
                  tooltip: movie.isFavorite ? 'Remove favorite' : 'Favorite',
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, anim) =>
                        ScaleTransition(scale: anim, child: child),
                    child: Icon(
                      movie.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      key: ValueKey(movie.isFavorite),
                      color: movie.isFavorite
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                  onPressed: onToggleFavorite,
                ),
              ),
              if (onToggleWatched != null)
                NextEpPressScale(
                  pressedScale: 0.90,
                  enableHaptic: true,
                  child: IconButton.filledTonal(
                    tooltip: watched ? 'Move to Wishlist' : 'Mark watched',
                    onPressed: onToggleWatched,
                    icon: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (child, anim) =>
                          ScaleTransition(scale: anim, child: child),
                      child: Icon(
                        watched
                            ? Icons.check_circle_rounded
                            : Icons.check_rounded,
                        key: ValueKey(watched),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoviesEmptyState extends StatelessWidget {
  const _MoviesEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, size: 28, color: colors.onPrimaryContainer),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onAction,
                  child: Text(actionLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatDateHeader(DateTime day) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return 'TODAY';
  if (diff == 1) return 'TOMORROW';
  const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
  const months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  return '${weekdays[day.weekday - 1]}, ${months[day.month - 1]} ${day.day}, ${day.year}';
}

String _formatShortDate(DateTime date) {
  const months = [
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
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}
