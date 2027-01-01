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

enum _WatchingSubFilter {
  active('Active'),
  completed('Completed'),
  onHold('On Hold'),
  dropped('Dropped'),
  favorites('Favorites');

  const _WatchingSubFilter(this.label);
  final String label;
}

/// Shows tab with 3 clear top tabs: `WATCHING` | `WISHLIST` | `UPCOMING`.
class ShowsScreen extends ConsumerStatefulWidget {
  const ShowsScreen({super.key});

  @override
  ConsumerState<ShowsScreen> createState() => _ShowsScreenState();
}

class _ShowsScreenState extends ConsumerState<ShowsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  _WatchingSubFilter _watchingFilter = _WatchingSubFilter.active;
  String _searchQuery = '';
  bool _showSearch = false;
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

  Future<void> _markEpisodeWatched(ShowUpNextItem item) async {
    final episode = item.nextEpisode;
    if (episode == null) return;
    final show = item.show;
    final previousStatus = show.status;
    final repo = ref.read(metadataRepositoryProvider);
    await repo.setEpisodeWatched(
      episode.localId,
      watched: true,
      showLocalId: show.localId,
    );

    if (!mounted) return;
    final completesSeries = item.totalEpisodesCount > 0 &&
        item.watchedCount + 1 >= item.totalEpisodesCount;
    final completesSeason = item.seasonTotalCount > 0 &&
        item.seasonWatchedCount + 1 >= item.seasonTotalCount;

    if (completesSeries) {
      triggerCelebration(context, ref, intensity: CelebrationIntensity.grand);
    } else if (completesSeason) {
      triggerCelebration(
        context,
        ref,
        intensity: CelebrationIntensity.standard,
      );
    }

    final code =
        'S${episode.seasonNumber.toString().padLeft(2, '0')}E${episode.episodeNumber.toString().padLeft(2, '0')}';
    NextEpToast.show(
      context,
      message: completesSeries
          ? 'Completed all of ${show.title}!'
          : completesSeason
              ? 'Completed ${show.title} Season ${episode.seasonNumber}!'
              : 'Marked ${show.title} $code watched',
      icon: (completesSeries || completesSeason)
          ? Icons.celebration_rounded
          : Icons.check_circle_rounded,
      actionLabel: 'Undo',
      onAction: () async {
        await repo.setEpisodeWatched(episode.localId, watched: false);
        await repo.updateStatus(show.localId, previousStatus);
      },
    );
  }

  void _openDetail(Show show) {
    context.push(
      AppRoutes.mediaDetailPath(
        mediaType: show.mediaType,
        externalId: show.externalId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final upNextAsync = ref.watch(tvUpNextItemsProvider);
    final showsAsync = ref.watch(libraryShowsProvider);
    final episodesAsync = ref.watch(allTrackedEpisodesProvider);
    final tvNudge = ref.watch(activeFavoriteNudgeProvider(MediaType.tv));

    return Scaffold(
      appBar: AppBar(
        title: _showSearch
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Filter your shows...',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (value) =>
                    setState(() => _searchQuery = value.trim().toLowerCase()),
              )
            : const Text('Shows'),
        actions: [
          IconButton(
            tooltip: _showSearch ? 'Close filter' : 'Filter shows',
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
          tabs: const ['WATCHING', 'WISHLIST', 'UPCOMING'],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _ShowsWatchingTab(
            upNextAsync: upNextAsync,
            filter: _watchingFilter,
            searchQuery: _searchQuery,
            nudge: tvNudge,
            onFilterChanged: (f) => setState(() => _watchingFilter = f),
            onDismissNudge: () => ref
                .read(favoriteNudgeControllerProvider.notifier)
                .snooze(MediaType.tv),
            onCheckOff: _markEpisodeWatched,
            onOpenDetail: _openDetail,
            onExplore: () => context.go(AppRoutes.explore),
          ),
          _ShowsWishlistTab(
            upNextAsync: upNextAsync,
            searchQuery: _searchQuery,
            onStartFirstEpisode: _markEpisodeWatched,
            onOpenDetail: _openDetail,
            onExplore: () => context.go(AppRoutes.explore),
          ),
          _ShowsUpcomingTab(
            showsAsync: showsAsync,
            episodesAsync: episodesAsync,
            searchQuery: _searchQuery,
            onRefresh: () async {
              final result = await ref
                  .read(continuingShowsSyncProvider.notifier)
                  .refreshNow(forceRefresh: true);
              if (!context.mounted) return;
              final msg = result.newEpisodesCount > 0
                  ? 'Found ${result.newEpisodesCount} new episode${result.newEpisodesCount == 1 ? '' : 's'}'
                  : result.refreshedCount > 0
                      ? 'Checked ${result.refreshedCount} continuing show${result.refreshedCount == 1 ? '' : 's'} — up to date'
                      : 'All shows are up to date';
              NextEpToast.show(
                context,
                message: msg,
                icon: Icons.refresh_rounded,
              );
            },
            onOpenDetail: _openDetail,
            onExplore: () => context.go(AppRoutes.explore),
          ),
        ],
      ),
    );
  }
}

class _ShowsWatchingTab extends StatelessWidget {
  const _ShowsWatchingTab({
    required this.upNextAsync,
    required this.filter,
    required this.searchQuery,
    required this.nudge,
    required this.onFilterChanged,
    required this.onDismissNudge,
    required this.onCheckOff,
    required this.onOpenDetail,
    required this.onExplore,
  });

  final AsyncValue<List<ShowUpNextItem>> upNextAsync;
  final _WatchingSubFilter filter;
  final String searchQuery;
  final FavoriteNudgeItem? nudge;
  final ValueChanged<_WatchingSubFilter> onFilterChanged;
  final VoidCallback onDismissNudge;
  final Future<void> Function(ShowUpNextItem item) onCheckOff;
  final ValueChanged<Show> onOpenDetail;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return upNextAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading shows: $err')),
      data: (allItems) {
        if (allItems.isEmpty) {
          return _EmptyShowsView(
            icon: Icons.tv_outlined,
            title: 'No shows being watched yet',
            subtitle:
                'Add series from Explore to your Wishlist or check off Episode 1 to track your Up Next progress offline.',
            actionLabel: 'Explore TV Shows',
            onAction: onExplore,
          );
        }

        final filtered = allItems.where((item) {
          if (searchQuery.isNotEmpty &&
              !item.show.title.toLowerCase().contains(searchQuery)) {
            return false;
          }
          return switch (filter) {
            _WatchingSubFilter.active =>
              item.show.status == ShowStatus.watching,
            _WatchingSubFilter.completed =>
              item.show.status == ShowStatus.completed,
            _WatchingSubFilter.onHold => item.show.status == ShowStatus.onHold,
            _WatchingSubFilter.dropped =>
              item.show.status == ShowStatus.dropped,
            _WatchingSubFilter.favorites => item.show.isFavorite,
          };
        }).toList();

        final showNudge = nudge != null &&
            filter == _WatchingSubFilter.active &&
            searchQuery.isEmpty;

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
                itemCount: _WatchingSubFilter.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final candidate = _WatchingSubFilter.values[index];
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
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              filter == _WatchingSubFilter.active
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.filter_list_off_rounded,
                              size: 40,
                              color: colors.primary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              filter == _WatchingSubFilter.active
                                  ? 'All caught up!'
                                  : 'No shows match this filter',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              filter == _WatchingSubFilter.active
                                  ? 'Start a series from your Wishlist or check Completed & Upcoming.'
                                  : 'Try switching filters or exploring more series.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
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
                            onDismiss: onDismissNudge,
                          );
                        }
                        final item = filtered[index - (showNudge ? 1 : 0)];
                        return _ShowUpNextCard(
                          item: item,
                          onTap: () => onOpenDetail(item.show),
                          onCheckOff: item.nextEpisode == null
                              ? null
                              : () => onCheckOff(item),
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

class _ShowsWishlistTab extends StatelessWidget {
  const _ShowsWishlistTab({
    required this.upNextAsync,
    required this.searchQuery,
    required this.onStartFirstEpisode,
    required this.onOpenDetail,
    required this.onExplore,
  });

  final AsyncValue<List<ShowUpNextItem>> upNextAsync;
  final String searchQuery;
  final Future<void> Function(ShowUpNextItem item) onStartFirstEpisode;
  final ValueChanged<Show> onOpenDetail;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return upNextAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading shows: $err')),
      data: (allItems) {
        final wishlist = allItems.where((item) {
          if (searchQuery.isNotEmpty &&
              !item.show.title.toLowerCase().contains(searchQuery)) {
            return false;
          }
          return item.show.status == ShowStatus.wishlist;
        }).toList()
          ..sort((a, b) {
            if (a.show.isFavorite != b.show.isFavorite) {
              return a.show.isFavorite ? -1 : 1;
            }
            return a.show.title
                .toLowerCase()
                .compareTo(b.show.title.toLowerCase());
          });

        if (wishlist.isEmpty) {
          return _EmptyShowsView(
            icon: Icons.bookmark_border_rounded,
            title: 'Your TV wishlist is empty',
            subtitle:
                'Save shows you want to watch later from Explore. As soon as you check off Episode 1, they move automatically into Watching.',
            actionLabel: 'Explore TV Shows',
            onAction: onExplore,
          );
        }

        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: wishlist.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = wishlist[index];
            return _ShowUpNextCard(
              item: item,
              isWishlistCard: true,
              onTap: () => onOpenDetail(item.show),
              onCheckOff: item.nextEpisode == null
                  ? null
                  : () => onStartFirstEpisode(item),
            );
          },
        );
      },
    );
  }
}

class _ShowUpNextCard extends StatelessWidget {
  const _ShowUpNextCard({
    required this.item,
    required this.onTap,
    this.isWishlistCard = false,
    this.onCheckOff,
  });

  final ShowUpNextItem item;
  final bool isWishlistCard;
  final VoidCallback onTap;
  final VoidCallback? onCheckOff;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final nextEp = item.nextEpisode;
    final isContinuing = isContinuingProductionStatus(item.show.productionStatus);
    final isEnded = isEndedProductionStatus(item.show.productionStatus);
    final hasFuturePremiere = item.show.releaseDate != null &&
        item.show.releaseDate!.toLocal().isAfter(DateTime.now());

    final badgeText = nextEp != null
        ? 'S${nextEp.seasonNumber.toString().padLeft(2, '0')} • E${nextEp.episodeNumber.toString().padLeft(2, '0')}'
        : hasFuturePremiere
            ? 'PREMIERES ${formatExactReleaseDate(item.show.releaseDate!).toUpperCase()}'
            : isContinuing
                ? (item.watchedCount > 0 ? 'CAUGHT UP • RETURNING' : 'RETURNING')
                : isEnded
                    ? item.show.productionStatus!.toUpperCase()
                    : item.show.status.label.toUpperCase();

    final subtitleText = nextEp != null
        ? nextEp.title
        : hasFuturePremiere
            ? 'Premieres ${formatExactReleaseDate(item.show.releaseDate!)} • ${formatReleaseCountdown(item.show.releaseDate!)}'
            : isContinuing && item.watchedCount > 0
                ? '${item.watchedCount}/${item.totalEpisodesCount} watched • Waiting for next season'
                : '${item.watchedCount}/${item.totalEpisodesCount} episodes watched';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              MediaPosterThumb(
                posterPath: item.show.posterPath,
                fallbackIcon: Icons.tv_outlined,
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
                            color: (nextEp == null && isEnded)
                                ? colors.surfaceContainerHighest
                                : colors.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: (nextEp == null && isEnded)
                                  ? colors.onSurfaceVariant
                                  : colors.onPrimaryContainer,
                            ),
                          ),
                        ),
                        if (item.unwatchedAiredCount > 1) ...[
                          const SizedBox(width: 6),
                          Text(
                            isWishlistCard
                                ? '${item.totalEpisodesCount} eps'
                                : '+${item.unwatchedAiredCount - 1} left',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (item.show.isFavorite) ...[
                          const Spacer(),
                          Icon(
                            Icons.favorite_rounded,
                            size: 15,
                            color: colors.primary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.show.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (!isWishlistCard) ...[
                      const SizedBox(height: 10),
                      NextEpAnimatedProgressBar(
                        value: item.seasonProgress,
                        minHeight: 5,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (onCheckOff != null)
                NextEpPressScale(
                  pressedScale: 0.90,
                  enableHaptic: true,
                  child: IconButton.filledTonal(
                    tooltip: isWishlistCard
                        ? 'Start watching (mark E01 watched)'
                        : 'Mark episode watched',
                    onPressed: onCheckOff,
                    icon: const Icon(Icons.check_rounded),
                  ),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  color: colors.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShowsUpcomingTab extends StatelessWidget {
  const _ShowsUpcomingTab({
    required this.showsAsync,
    required this.episodesAsync,
    required this.searchQuery,
    required this.onRefresh,
    required this.onOpenDetail,
    required this.onExplore,
  });

  final AsyncValue<List<Show>> showsAsync;
  final AsyncValue<List<Episode>> episodesAsync;
  final String searchQuery;
  final Future<void> Function() onRefresh;
  final ValueChanged<Show> onOpenDetail;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (showsAsync.isLoading || episodesAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final shows = (showsAsync.value ?? const <Show>[]).where((s) {
      if (searchQuery.isNotEmpty &&
          !s.title.toLowerCase().contains(searchQuery)) {
        return false;
      }
      return true;
    }).toList();
    final episodes = episodesAsync.value ?? const <Episode>[];
    final now = DateTime.now();

    final groups = computeCalendarGroups(
      shows: shows,
      episodes: episodes,
      now: now,
      includeTv: true,
      includeMovies: false,
      includeRecentPast: false,
    );
    final continuingShows = computeContinuingShowsUpcoming(
      shows: shows,
      episodes: episodes,
      now: now,
    );

    if (groups.isEmpty && continuingShows.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            const ReleaseReminderBanner(mediaType: MediaType.tv),
            const SizedBox(height: 20),
            _EmptyShowsView(
              icon: Icons.event_outlined,
              title: 'No upcoming episodes',
              subtitle:
                  'Add ongoing or upcoming TV shows to your Wishlist or Watching list to see future air dates and returning seasons.',
              actionLabel: 'Explore On-Air Shows',
              onAction: onExplore,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const ReleaseReminderBanner(mediaType: MediaType.tv),
          if (groups.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (var i = 0; i < groups.length; i++) ...[
              Padding(
                padding: EdgeInsets.only(
                  left: 4,
                  top: i == 0 ? 0 : 14,
                  bottom: 8,
                ),
                child: Text(
                  _formatDayHeader(groups[i].day),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              for (final entry in groups[i].entries) ...[
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onOpenDetail(entry.show),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          MediaPosterThumb(
                            posterPath: entry.show.posterPath,
                            width: 48,
                            height: 72,
                            fallbackIcon: Icons.tv_outlined,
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
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                    if (entry.show.isFavorite) ...[
                                      const Spacer(),
                                      Icon(
                                        Icons.favorite_rounded,
                                        size: 14,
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
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'S${entry.episode!.seasonNumber.toString().padLeft(2, '0')}E${entry.episode!.episodeNumber.toString().padLeft(2, '0')} • ${entry.episode!.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
          ],
          if (continuingShows.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.only(
                left: 4,
                top: groups.isEmpty ? 16 : 18,
                bottom: 8,
              ),
              child: Text(
                'RETURNING & COMING SOON',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
              ),
            ),
            for (final item in continuingShows) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onOpenDetail(item.show),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        MediaPosterThumb(
                          posterPath: item.show.posterPath,
                          width: 48,
                          height: 72,
                          fallbackIcon: Icons.tv_outlined,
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
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      item.premiereDate != null
                                          ? formatReleaseCountdown(
                                              item.premiereDate!,
                                              now: now,
                                            )
                                          : item.statusLabel.toUpperCase(),
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colors.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                  if (item.premiereDate != null) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      formatExactReleaseDate(
                                        item.premiereDate!,
                                        now: now,
                                      ),
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                  if (item.show.isFavorite) ...[
                                    const Spacer(),
                                    Icon(
                                      Icons.favorite_rounded,
                                      size: 14,
                                      color: colors.primary,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                item.show.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.premiereDate != null
                                    ? '${item.statusLabel} • Premieres ${formatExactReleaseDate(item.premiereDate!, now: now)}'
                                    : 'New season expected • Release date TBA',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
        ],
      ),
    );
  }
}

class _EmptyShowsView extends StatelessWidget {
  const _EmptyShowsView({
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

String _formatDayHeader(DateTime day) {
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
