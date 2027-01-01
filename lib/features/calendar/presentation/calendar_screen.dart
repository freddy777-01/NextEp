import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/widgets/nextep_toast.dart';
import '../../tracking/data/tracking_providers.dart';
import '../../tracking/presentation/widgets/tv_time_top_tabs.dart';

enum _CalendarScope {
  all('All'),
  tv('TV Shows'),
  movies('Movies');

  const _CalendarScope(this.label);
  final String label;
}

/// Offline-first Calendar tab grouping tracked TV episode air dates & movie releases by day.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  _CalendarScope _scope = _CalendarScope.all;
  bool _includeRecentPast = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final showsAsync = ref.watch(libraryShowsProvider);
    final episodesAsync = ref.watch(allTrackedEpisodesProvider);

    final isLoading = showsAsync.isLoading || episodesAsync.isLoading;
    final shows = showsAsync.value ?? const <Show>[];
    final episodes = episodesAsync.value ?? const <Episode>[];

    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final groups = computeCalendarGroups(
      shows: shows,
      episodes: episodes,
      now: now,
      includeTv: _scope != _CalendarScope.movies,
      includeMovies: _scope != _CalendarScope.tv,
      includeRecentPast: _includeRecentPast,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                for (final candidate in _CalendarScope.values) ...[
                  ChoiceChip(
                    label: Text(candidate.label),
                    selected: candidate == _scope,
                    onSelected: (_) => setState(() => _scope = candidate),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 8),
                ],
                FilterChip(
                  label: const Text('Past 7 days'),
                  selected: _includeRecentPast,
                  onSelected: (value) =>
                      setState(() => _includeRecentPast = value),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : groups.isEmpty
                    ? Center(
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
                                    child: Icon(
                                      Icons.calendar_month_outlined,
                                      size: 28,
                                      color: colors.onPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No upcoming air dates',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Track ongoing TV shows or upcoming movies from Explore to build your offline release calendar.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: () =>
                                        context.go(AppRoutes.explore),
                                    child: const Text('Explore Upcoming'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          4,
                          16,
                          24 + MediaQuery.paddingOf(context).bottom,
                        ),
                        itemCount: groups.length,
                        itemBuilder: (context, index) {
                          final group = groups[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 4,
                                    bottom: 8,
                                  ),
                                  child: Text(
                                    formatCalendarDayHeading(group.day)
                                        .toUpperCase(),
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      for (var i = 0;
                                          i < group.entries.length;
                                          i++) ...[
                                        if (i > 0) const Divider(),
                                        _CalendarEntryTile(
                                          entry: group.entries[i],
                                          isAired: !group.entries[i].date
                                              .isAfter(todayEnd),
                                          onTap: () => context.push(
                                            AppRoutes.mediaDetailPath(
                                              mediaType:
                                                  group.entries[i].show.mediaType,
                                              externalId:
                                                  group.entries[i].show.externalId,
                                            ),
                                          ),
                                          onToggleEpisode: group.entries[i].episode ==
                                                  null
                                              ? null
                                              : () {
                                                  final entry =
                                                      group.entries[i];
                                                  final ep = entry.episode!;
                                                  final nextWatched =
                                                      !ep.watched;
                                                  final repo = ref.read(
                                                    metadataRepositoryProvider,
                                                  );
                                                  repo.setEpisodeWatched(
                                                    ep.localId,
                                                    watched: nextWatched,
                                                  );
                                                  final code =
                                                      'S${ep.seasonNumber.toString().padLeft(2, '0')}E${ep.episodeNumber.toString().padLeft(2, '0')}';
                                                  NextEpToast.show(
                                                    context,
                                                    message: nextWatched
                                                        ? 'Marked ${entry.show.title} $code watched'
                                                        : 'Marked ${entry.show.title} $code unwatched',
                                                    actionLabel: 'Undo',
                                                    onAction: () =>
                                                        repo.setEpisodeWatched(
                                                      ep.localId,
                                                      watched: !nextWatched,
                                                    ),
                                                  );
                                                },
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _CalendarEntryTile extends StatelessWidget {
  const _CalendarEntryTile({
    required this.entry,
    required this.isAired,
    required this.onTap,
    required this.onToggleEpisode,
  });

  final CalendarEntry entry;
  final bool isAired;
  final VoidCallback onTap;
  final VoidCallback? onToggleEpisode;

  @override
  Widget build(BuildContext context) {
    final ep = entry.episode;
    final colors = Theme.of(context).colorScheme;

    return ListTile(
      leading: MediaPosterThumb(
        posterPath: entry.show.posterPath,
        width: 40,
        height: 58,
        fallbackIcon: entry.isMovie
            ? Icons.local_movies_outlined
            : Icons.tv_outlined,
      ),
      title: Text(
        entry.show.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        ep != null
            ? 'S${ep.seasonNumber.toString().padLeft(2, '0')}E${ep.episodeNumber.toString().padLeft(2, '0')} • ${ep.title}'
            : 'Movie release',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: ep != null && isAired
          ? IconButton.filledTonal(
              tooltip: ep.watched ? 'Mark unwatched' : 'Mark watched',
              onPressed: onToggleEpisode,
              icon: Icon(
                ep.watched ? Icons.check_circle_rounded : Icons.check_rounded,
              ),
            )
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                entry.isMovie ? 'MOVIE' : 'TV',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onPrimaryContainer,
                    ),
              ),
            ),
      onTap: onTap,
    );
  }
}
