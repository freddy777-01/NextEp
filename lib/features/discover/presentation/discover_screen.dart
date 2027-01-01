import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/metadata/models/discover_filter.dart';
import '../../../core/metadata/models/media_genres.dart';
import '../../../core/metadata/models/media_models.dart';
import '../../../core/widgets/nextep_motion.dart';
import '../../../core/widgets/nextep_shimmer.dart';
import '../data/genre_preferences_provider.dart';
import 'widgets/discover_filter_sheet.dart';
import 'widgets/genre_picker_sheet.dart';
import 'widgets/poster_card.dart';

enum _ExplorePill {
  discover('DISCOVER', [
    CatalogFeedType.trendingMovies,
    CatalogFeedType.trendingTv,
    CatalogFeedType.upcomingMovies,
    CatalogFeedType.popularTv,
  ]),
  movies('MOVIES', [
    CatalogFeedType.trendingMovies,
    CatalogFeedType.upcomingMovies,
    CatalogFeedType.popularMovies,
    CatalogFeedType.topRatedMovies,
  ]),
  tvShows('TV SHOWS', [
    CatalogFeedType.trendingTv,
    CatalogFeedType.onTheAirTv,
    CatalogFeedType.popularTv,
  ]),
  upcoming('UPCOMING', [
    CatalogFeedType.upcomingMovies,
    CatalogFeedType.onTheAirTv,
  ]),
  topRated('TOP RATED', [
    CatalogFeedType.topRatedMovies,
    CatalogFeedType.popularMovies,
  ]);

  const _ExplorePill(this.label, this.feeds);

  final String label;
  final List<CatalogFeedType> feeds;
}

/// TV Time-inspired Explore screen with minimal Search bar, Misty Seafoam pill filters,
/// Upcoming time-window filters, and hybrid "You May Like" recommendations.
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _filterScrollController = ScrollController();
  Timer? _debounce;
  _ExplorePill _selectedPill = _ExplorePill.discover;
  UpcomingWindow _upcomingWindow = UpcomingWindow.all;
  String _activeQuery = '';
  bool _isSearching = false;
  List<MediaSummary> _searchResults = const [];
  String? _searchError;

  // Explore discovery filter state
  DiscoverFilter _activeFilter = const DiscoverFilter();
  final List<MediaSummary> _filteredItems = [];
  final Set<String> _filteredSeenKeys = {};
  int _filterNextPage = 1;
  bool _isFilterLoading = false;
  bool _isFilterLoadingMore = false;
  bool _filterHasMore = true;
  String? _filterError;
  int _filterRequestId = 0;

  @override
  void initState() {
    super.initState();
    _filterScrollController.addListener(_onFilterScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _filterScrollController
      ..removeListener(_onFilterScroll)
      ..dispose();
    super.dispose();
  }

  void _onFilterScroll() {
    if (!_activeFilter.isActive ||
        !_filterHasMore ||
        _isFilterLoading ||
        _isFilterLoadingMore) {
      return;
    }
    final pos = _filterScrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 320) {
      unawaited(_loadFilteredPage());
    }
  }

  Future<void> _openFilterSheet() async {
    final initial = _activeFilter.isActive
        ? _activeFilter
        : _activeFilter.copyWith(
            mediaType: _selectedPill == _ExplorePill.tvShows
                ? MediaType.tv
                : MediaType.movie,
          );
    final updated = await showDiscoverFilterSheet(
      context,
      initialFilter: initial,
    );
    if (updated == null || !mounted) return;
    _applyFilter(updated);
  }

  void _applyFilter(DiscoverFilter next) {
    final normalized = next.hasAnyCriteria
        ? next.copyWith(applied: true)
        : DiscoverFilter(mediaType: next.mediaType, applied: false);
    setState(() {
      _activeFilter = normalized;
      if (!normalized.isActive) {
        _filteredItems.clear();
        _filteredSeenKeys.clear();
        _filterError = null;
        _isFilterLoading = false;
        _isFilterLoadingMore = false;
      }
    });
    if (normalized.isActive) {
      unawaited(_loadFilteredPage(reset: true));
    }
  }

  Future<void> _loadFilteredPage({bool reset = false}) async {
    if (!_activeFilter.isActive) return;
    if (!reset && (_isFilterLoadingMore || !_filterHasMore)) return;

    final requestId = ++_filterRequestId;
    final filter = _activeFilter;
    final pageToLoad = reset ? 1 : _filterNextPage;

    setState(() {
      if (reset) {
        _isFilterLoading = true;
        _filterError = null;
      } else {
        _isFilterLoadingMore = true;
      }
    });

    try {
      final fetched = await ref
          .read(metadataRepositoryProvider)
          .discoverWithFilter(filter, page: pageToLoad);
      if (!mounted || requestId != _filterRequestId) return;

      setState(() {
        if (reset) {
          _filteredItems.clear();
          _filteredSeenKeys.clear();
          _filterNextPage = 1;
          _filterHasMore = true;
        }
        var added = 0;
        for (final item in fetched) {
          if (_filteredSeenKeys.add(item.key)) {
            _filteredItems.add(item);
            added++;
          }
        }
        _filterNextPage = pageToLoad + 1;
        _filterHasMore = fetched.isNotEmpty && added > 0;
        _isFilterLoading = false;
        _isFilterLoadingMore = false;
        _filterError = null;
      });
    } on MetadataException catch (e) {
      if (!mounted || requestId != _filterRequestId) return;
      setState(() {
        _isFilterLoading = false;
        _isFilterLoadingMore = false;
        if (_filteredItems.isEmpty) {
          _filterError = e.message;
        } else {
          _filterHasMore = false;
        }
      });
    } catch (_) {
      if (!mounted || requestId != _filterRequestId) return;
      setState(() {
        _isFilterLoading = false;
        _isFilterLoadingMore = false;
        if (_filteredItems.isEmpty) {
          _filterError = 'Loading failed.';
        } else {
          _filterHasMore = false;
        }
      });
    }
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _activeQuery = '';
        _searchResults = const [];
        _searchError = null;
        _isSearching = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_runSearch(trimmed));
    });
  }

  Future<void> _runSearch(String query) async {
    setState(() {
      _activeQuery = query;
      _isSearching = true;
      _searchError = null;
    });

    try {
      final results = await ref.read(metadataRepositoryProvider).search(query);
      if (!mounted || _activeQuery != query) return;
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    } on MetadataException catch (e) {
      if (!mounted || _activeQuery != query) return;
      setState(() {
        _searchError = e.message;
        _isSearching = false;
      });
    } catch (_) {
      if (!mounted || _activeQuery != query) return;
      setState(() {
        _searchError = 'Loading failed.';
        _isSearching = false;
      });
    }
  }

  Future<void> _refreshFeeds() async {
    final repo = ref.read(metadataRepositoryProvider);
    final tasks = <Future<void>>[
      for (final feed in _selectedPill.feeds)
        () async {
          if (feed == CatalogFeedType.upcomingMovies &&
              _selectedPill == _ExplorePill.upcoming) {
            await repo.getUpcomingMovies(_upcomingWindow, forceRefresh: true);
            ref.invalidate(upcomingMoviesByWindowProvider(_upcomingWindow));
          } else {
            await repo.getCatalogFeed(feed, forceRefresh: true);
            ref.invalidate(catalogFeedProvider(feed));
          }
        }(),
    ];

    for (final type in [MediaType.movie, MediaType.tv]) {
      final profile = ref.read(resolvedTasteProfileProvider(type));
      if (profile.tmdbIds.isNotEmpty) {
        tasks.add(() async {
          await repo.getPersonalizedFeed(
            mediaType: type,
            genreIds: profile.tmdbIds,
            forceRefresh: true,
          );
          ref.invalidate(
            personalizedFeedProvider((
              mediaType: type,
              genreIdsKey: profile.cacheKey,
            )),
          );
        }());
      }
    }

    await Future.wait(tasks);
  }

  void _openDetail(MediaSummary item) {
    context.push(
      AppRoutes.mediaDetailPath(
        mediaType: item.mediaType,
        externalId: item.externalId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final config = ref.watch(appConfigProvider);
    final libraryShows = ref.watch(libraryShowsProvider).value ?? const <Show>[];
    final genrePrefs = ref.watch(genrePreferencesProvider);
    final movieTaste = ref.watch(resolvedTasteProfileProvider(MediaType.movie));
    final tvTaste = ref.watch(resolvedTasteProfileProvider(MediaType.tv));
    final trackedMap = <String, Show>{
      for (final show in libraryShows)
        '${show.source.storageKey}:${show.mediaType.storageKey}:${show.externalId}':
            show,
    };

    final showGenrePrompt = !genrePrefs.hasExplicitGenres &&
        !genrePrefs.promptDismissed &&
        (_selectedPill == _ExplorePill.discover ||
            _selectedPill == _ExplorePill.movies ||
            _selectedPill == _ExplorePill.tvShows);

    final showMoviesForYou = movieTaste.tmdbIds.isNotEmpty &&
        (_selectedPill == _ExplorePill.discover ||
            _selectedPill == _ExplorePill.movies);
    final showTvForYou = tvTaste.tmdbIds.isNotEmpty &&
        (_selectedPill == _ExplorePill.discover ||
            _selectedPill == _ExplorePill.tvShows);

    final sections = <Widget>[
      if (showGenrePrompt)
        _GenrePersonalizePromptCard(
          onCustomize: () => showGenrePickerSheet(context, ref),
        ),
      if (showMoviesForYou)
        _PersonalizedCarouselSection(
          mediaType: MediaType.movie,
          profile: movieTaste,
          trackedMap: trackedMap,
          onTap: _openDetail,
          onEditGenres: () => showGenrePickerSheet(context, ref),
        ),
      if (showTvForYou)
        _PersonalizedCarouselSection(
          mediaType: MediaType.tv,
          profile: tvTaste,
          trackedMap: trackedMap,
          onTap: _openDetail,
          onEditGenres: () => showGenrePickerSheet(context, ref),
        ),
      for (final feed in _selectedPill.feeds)
        if (feed == CatalogFeedType.upcomingMovies &&
            _selectedPill == _ExplorePill.upcoming)
          _UpcomingMoviesWindowSection(
            window: _upcomingWindow,
            trackedMap: trackedMap,
            onWindowChanged: (w) => setState(() => _upcomingWindow = w),
            onTap: _openDetail,
          )
        else
          _CatalogCarouselSection(
            feed: feed,
            trackedMap: trackedMap,
            onTap: _openDetail,
          ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // TV Time-inspired clean underlined Search header + compact Filter icon
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: _onSearchChanged,
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          textInputAction: TextInputAction.search,
                          onSubmitted: (value) {
                            _debounce?.cancel();
                            if (value.trim().isNotEmpty) {
                              unawaited(_runSearch(value.trim()));
                            }
                          },
                          decoration: InputDecoration(
                            hintText: 'Search movies & TV shows',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 26,
                              color: colors.onSurfaceVariant,
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear search',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () {
                                      _searchController.clear();
                                      _onSearchChanged('');
                                    },
                                  )
                                : null,
                          ),
                        ),
                      ),
                      if (config.hasTmdbCredentials && _activeQuery.isEmpty)
                        IconButton(
                          tooltip: 'Filter explore',
                          onPressed: _openFilterSheet,
                          icon: Badge(
                            isLabelVisible: _activeFilter.isActive,
                            label: Text('${_activeFilter.activeCount}'),
                            backgroundColor: colors.primary,
                            textColor: colors.onPrimary,
                            child: Icon(
                              Icons.tune_rounded,
                              color: _activeFilter.isActive
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Divider(color: colors.outline, height: 1),
                ],
              ),
            ),
            if (!config.hasTmdbCredentials)
              const Expanded(child: _MissingCredentialsNotice())
            else if (_activeQuery.isNotEmpty)
              Expanded(
                child: _SearchResultsBody(
                  query: _activeQuery,
                  isLoading: _isSearching,
                  error: _searchError,
                  results: _searchResults,
                  trackedMap: trackedMap,
                  onRetry: () => unawaited(_runSearch(_activeQuery)),
                  onTap: _openDetail,
                ),
              )
            else if (_activeFilter.isActive)
              Expanded(
                child: _FilteredDiscoverBody(
                  filter: _activeFilter,
                  scrollController: _filterScrollController,
                  isLoading: _isFilterLoading,
                  isLoadingMore: _isFilterLoadingMore,
                  error: _filterError,
                  items: _filteredItems,
                  trackedMap: trackedMap,
                  onEditFilter: _openFilterSheet,
                  onUpdateFilter: _applyFilter,
                  onRefresh: () => _loadFilteredPage(reset: true),
                  onTap: _openDetail,
                ),
              )
            else ...[
              // Horizontal pill tabs inspired by TV Time Explore
              SizedBox(
                height: 58,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  itemCount: _ExplorePill.values.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final pill = _ExplorePill.values[index];
                    final selected = pill == _selectedPill;
                    return NextEpPressScale(
                      pressedScale: 0.94,
                      child: AnimatedContainer(
                        duration: NextEpMotion.fast,
                        curve: NextEpMotion.standardCurve,
                        decoration: ShapeDecoration(
                          color: selected
                              ? colors.primary
                              : colors.surfaceContainer,
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: selected ? colors.primary : colors.outline,
                            ),
                          ),
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: () {
                              if (!selected) {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedPill = pill);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 8,
                              ),
                              child: Center(
                                child: AnimatedDefaultTextStyle(
                                  duration: NextEpMotion.fast,
                                  style: theme.textTheme.labelMedium!.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                    color: selected
                                        ? colors.onPrimary
                                        : colors.onSurface,
                                  ),
                                  child: Text(pill.label),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refreshFeeds,
                  child: AnimatedSwitcher(
                    duration: NextEpMotion.medium,
                    switchInCurve: NextEpMotion.standardCurve,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.025),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: ListView.separated(
                      key: ValueKey(_selectedPill),
                      padding: EdgeInsets.only(
                        top: 6,
                        bottom: 28 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: sections.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 20),
                      itemBuilder: (context, index) => sections[index],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GenrePersonalizePromptCard extends ConsumerStatefulWidget {
  const _GenrePersonalizePromptCard({required this.onCustomize});

  final VoidCallback onCustomize;

  @override
  ConsumerState<_GenrePersonalizePromptCard> createState() =>
      _GenrePersonalizePromptCardState();
}

class _GenrePersonalizePromptCardState
    extends ConsumerState<_GenrePersonalizePromptCard> {
  final Set<String> _quickSelection = {};

  static const _featuredKeys = [
    'action',
    'comedy',
    'drama',
    'scifi',
    'thriller',
    'animation',
    'mystery',
    'horror',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        color: colors.primaryContainer.withValues(alpha: 0.45),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'What genres do you love?',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Dismiss',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => ref
                        .read(genrePreferencesProvider.notifier)
                        .dismissPrompt(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Pick a few genres to unlock "Movies You May Like" & "Shows You May Like" — saved locally.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final key in _featuredKeys)
                    if (MediaGenres.byKey(key) case final genre?)
                      FilterChip(
                        label: Text(genre.label),
                        selected: _quickSelection.contains(key),
                        visualDensity: VisualDensity.compact,
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _quickSelection.add(key);
                            } else {
                              _quickSelection.remove(key);
                            }
                          });
                        },
                      ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton(
                    onPressed: _quickSelection.isEmpty
                        ? widget.onCustomize
                        : () => ref
                            .read(genrePreferencesProvider.notifier)
                            .setFavoriteGenres(_quickSelection),
                    child: Text(
                      _quickSelection.isEmpty
                          ? 'Browse All Genres'
                          : 'Personalize (${_quickSelection.length})',
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_quickSelection.isNotEmpty)
                    TextButton(
                      onPressed: widget.onCustomize,
                      child: const Text('More genres'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonalizedCarouselSection extends ConsumerWidget {
  const _PersonalizedCarouselSection({
    required this.mediaType,
    required this.profile,
    required this.trackedMap,
    required this.onTap,
    required this.onEditGenres,
  });

  final MediaType mediaType;
  final ResolvedTasteProfile profile;
  final Map<String, Show> trackedMap;
  final ValueChanged<MediaSummary> onTap;
  final VoidCallback onEditGenres;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final asyncItems = ref.watch(
      personalizedFeedProvider((
        mediaType: mediaType,
        genreIdsKey: profile.cacheKey,
      )),
    );
    final title = mediaType == MediaType.movie
        ? 'Movies You May Like'
        : 'Shows You May Like';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => context.push(
              AppRoutes.personalizedFeedPath(mediaType),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (profile.labels.isNotEmpty)
                          Text(
                            'Based on ${profile.labels.join(', ')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onEditGenres,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Edit'),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    'See all',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 268,
          child: asyncItems.when(
            loading: () => ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: 5,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, _) => _PosterSkeleton(colors: colors),
            ),
            error: (error, _) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 32,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        error is MetadataException
                            ? error.message
                            : 'Loading failed.',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            data: (items) {
              // Exclude titles already tracked in the user's local library.
              final fresh =
                  items.where((i) => !trackedMap.containsKey(i.key)).toList();
              final display = fresh.isNotEmpty ? fresh : items;
              if (display.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'No recommendations found for these genres right now.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: display.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final item = display[index];
                  final tracked = trackedMap[item.key];
                  return PosterCard(
                    item: item,
                    isTracked: tracked != null,
                    isFavorite: tracked?.isFavorite ?? false,
                    trackedStatus: tracked?.status,
                    onTap: () => onTap(item),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _UpcomingMoviesWindowSection extends ConsumerWidget {
  const _UpcomingMoviesWindowSection({
    required this.window,
    required this.trackedMap,
    required this.onWindowChanged,
    required this.onTap,
  });

  final UpcomingWindow window;
  final Map<String, Show> trackedMap;
  final ValueChanged<UpcomingWindow> onWindowChanged;
  final ValueChanged<MediaSummary> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final asyncItems = ref.watch(upcomingMoviesByWindowProvider(window));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => context.push(
              AppRoutes.catalogFeedPath(
                CatalogFeedType.upcomingMovies,
                upcomingWindow: window,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Upcoming Movies',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  Text(
                    'See all',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: UpcomingWindow.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final option = UpcomingWindow.values[index];
              return ChoiceChip(
                label: Text(option.label),
                selected: option == window,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onWindowChanged(option),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 268,
          child: asyncItems.when(
            loading: () => ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: 5,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, _) => _PosterSkeleton(colors: colors),
            ),
            error: (error, _) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 32,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        error is MetadataException
                            ? error.message
                            : 'Loading failed.',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () => ref.invalidate(
                          upcomingMoviesByWindowProvider(window),
                        ),
                        child: const Text('RELOAD'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'No upcoming movies scheduled for ${window.label}.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final tracked = trackedMap[item.key];
                  return PosterCard(
                    item: item,
                    isTracked: tracked != null,
                    isFavorite: tracked?.isFavorite ?? false,
                    trackedStatus: tracked?.status,
                    showExactReleaseDate: true,
                    onTap: () => onTap(item),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CatalogCarouselSection extends ConsumerWidget {
  const _CatalogCarouselSection({
    required this.feed,
    required this.trackedMap,
    required this.onTap,
  });

  final CatalogFeedType feed;
  final Map<String, Show> trackedMap;
  final ValueChanged<MediaSummary> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final asyncItems = ref.watch(catalogFeedProvider(feed));
    final isUpcoming = feed == CatalogFeedType.upcomingMovies;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => context.push(AppRoutes.catalogFeedPath(feed)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      feed.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  Text(
                    'See all',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 268,
          child: asyncItems.when(
            loading: () => ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: 5,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, _) => _PosterSkeleton(colors: colors),
            ),
            error: (error, _) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 32,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        error is MetadataException
                            ? error.message
                            : 'Loading failed.',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () =>
                            ref.invalidate(catalogFeedProvider(feed)),
                        child: const Text('RELOAD'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'No titles available right now.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final tracked = trackedMap[item.key];
                  return PosterCard(
                    item: item,
                    isTracked: tracked != null,
                    isFavorite: tracked?.isFavorite ?? false,
                    trackedStatus: tracked?.status,
                    showExactReleaseDate: isUpcoming,
                    onTap: () => onTap(item),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SearchResultsBody extends StatelessWidget {
  const _SearchResultsBody({
    required this.query,
    required this.isLoading,
    required this.error,
    required this.results,
    required this.trackedMap,
    required this.onRetry,
    required this.onTap,
  });

  final String query;
  final bool isLoading;
  final String? error;
  final List<MediaSummary> results;
  final Map<String, Show> trackedMap;
  final VoidCallback onRetry;
  final ValueChanged<MediaSummary> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 44,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                onPressed: onRetry,
                child: const Text('RELOAD'),
              ),
            ],
          ),
        ),
      );
    }

    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No movies or TV shows found for "$query".',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return GridView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        mainAxisSpacing: 16,
        crossAxisSpacing: 12,
        childAspectRatio: 0.48,
      ),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final item = results[index];
        final tracked = trackedMap[item.key];
        return PosterCard(
          item: item,
          width: double.infinity,
          isTracked: tracked != null,
          isFavorite: tracked?.isFavorite ?? false,
          trackedStatus: tracked?.status,
          showMediaTypeBadge: true,
          onTap: () => onTap(item),
        );
      },
    );
  }
}

class _FilteredDiscoverBody extends StatelessWidget {
  const _FilteredDiscoverBody({
    required this.filter,
    required this.scrollController,
    required this.isLoading,
    required this.isLoadingMore,
    required this.error,
    required this.items,
    required this.trackedMap,
    required this.onEditFilter,
    required this.onUpdateFilter,
    required this.onRefresh,
    required this.onTap,
  });

  final DiscoverFilter filter;
  final ScrollController scrollController;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final List<MediaSummary> items;
  final Map<String, Show> trackedMap;
  final VoidCallback onEditFilter;
  final ValueChanged<DiscoverFilter> onUpdateFilter;
  final Future<void> Function() onRefresh;
  final ValueChanged<MediaSummary> onTap;

  List<Widget> _buildActiveChips(BuildContext context) {
    final chips = <Widget>[
      ActionChip(
        avatar: const Icon(Icons.tune_rounded, size: 16),
        label: Text(filter.mediaType == MediaType.movie ? 'Movies' : 'TV Shows'),
        visualDensity: VisualDensity.compact,
        onPressed: onEditFilter,
      ),
    ];

    if (filter.sortBy != DiscoverSortOption.popular) {
      chips.add(
        InputChip(
          label: Text(filter.sortBy.label),
          visualDensity: VisualDensity.compact,
          onDeleted: () => onUpdateFilter(
            filter.copyWith(sortBy: DiscoverSortOption.popular),
          ),
        ),
      );
    }

    for (final key in filter.genreKeys) {
      final genre = MediaGenres.byKey(key);
      if (genre == null) continue;
      chips.add(
        InputChip(
          label: Text(genre.label),
          visualDensity: VisualDensity.compact,
          onDeleted: () {
            final next = {...filter.genreKeys}..remove(key);
            onUpdateFilter(filter.copyWith(genreKeys: next));
          },
        ),
      );
    }

    if (filter.minRating != null) {
      chips.add(
        InputChip(
          label: Text('★ ${filter.minRating!.toStringAsFixed(1)}+'),
          visualDensity: VisualDensity.compact,
          onDeleted: () =>
              onUpdateFilter(filter.copyWith(clearMinRating: true)),
        ),
      );
    }

    if (filter.releasePeriodLabel() case final periodLabel?) {
      chips.add(
        InputChip(
          label: Text(periodLabel),
          visualDensity: VisualDensity.compact,
          onDeleted: () => onUpdateFilter(
            filter.copyWith(
              releaseEra: ReleaseEra.any,
              clearCustomYear: true,
              clearYearRange: true,
            ),
          ),
        ),
      );
    }

    if (filter.languageCode != null) {
      chips.add(
        InputChip(
          label: Text(DiscoverLanguage.labelFor(filter.languageCode) ?? ''),
          visualDensity: VisualDensity.compact,
          onDeleted: () =>
              onUpdateFilter(filter.copyWith(clearLanguageCode: true)),
        ),
      );
    }

    if (filter.mediaType == MediaType.movie &&
        filter.movieRuntime != MovieRuntimeFilter.any) {
      chips.add(
        InputChip(
          label: Text(filter.movieRuntime.label),
          visualDensity: VisualDensity.compact,
          onDeleted: () => onUpdateFilter(
            filter.copyWith(movieRuntime: MovieRuntimeFilter.any),
          ),
        ),
      );
    }

    if (filter.mediaType == MediaType.tv &&
        filter.tvSeriesStatus != TvSeriesStatusFilter.any) {
      chips.add(
        InputChip(
          label: Text(filter.tvSeriesStatus.label),
          visualDensity: VisualDensity.compact,
          onDeleted: () => onUpdateFilter(
            filter.copyWith(tvSeriesStatus: TvSeriesStatusFilter.any),
          ),
        ),
      );
    }

    if (filter.hideTracked) {
      chips.add(
        InputChip(
          label: const Text('New to Me'),
          visualDensity: VisualDensity.compact,
          onDeleted: () => onUpdateFilter(filter.copyWith(hideTracked: false)),
        ),
      );
    }

    chips.add(
      TextButton(
        onPressed: () => onUpdateFilter(
          DiscoverFilter(mediaType: filter.mediaType, applied: false),
        ),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: const Text('Clear'),
      ),
    );

    return chips;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visibleItems = filter.hideTracked
        ? items.where((i) => !trackedMap.containsKey(i.key)).toList()
        : items;

    final chips = _buildActiveChips(context);

    return Column(
      children: [
        SizedBox(
          height: 50,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: chips.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, index) => chips[index],
          ),
        ),
        Expanded(
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 40,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              error!,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                shape: const StadiumBorder(),
                              ),
                              onPressed: onRefresh,
                              child: const Text('RELOAD'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : visibleItems.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.filter_list_off_rounded,
                                  size: 40,
                                  color: colors.onSurfaceVariant,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No titles match these filters.',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Try broadening your rating, year, or genre selection.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.tonal(
                                  onPressed: onEditFilter,
                                  child: const Text('Adjust Filters'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: onRefresh,
                          child: CustomScrollView(
                            controller: scrollController,
                            slivers: [
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  16,
                                ),
                                sliver: SliverGrid(
                                  gridDelegate:
                                      const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 150,
                                    mainAxisSpacing: 16,
                                    crossAxisSpacing: 12,
                                    childAspectRatio: 0.48,
                                  ),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final item = visibleItems[index];
                                      final tracked = trackedMap[item.key];
                                      return PosterCard(
                                        item: item,
                                        width: double.infinity,
                                        isTracked: tracked != null,
                                        isFavorite:
                                            tracked?.isFavorite ?? false,
                                        trackedStatus: tracked?.status,
                                        onTap: () => onTap(item),
                                      );
                                    },
                                    childCount: visibleItems.length,
                                  ),
                                ),
                              ),
                              if (isLoadingMore)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      top: 8,
                                      bottom: 32 +
                                          MediaQuery.paddingOf(context).bottom,
                                    ),
                                    child: const Center(
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              else
                                SliverToBoxAdapter(
                                  child: SizedBox(
                                    height: 24 +
                                        MediaQuery.paddingOf(context).bottom,
                                  ),
                                ),
                            ],
                          ),
                        ),
        ),
      ],
    );
  }
}

class _PosterSkeleton extends StatelessWidget {
  const _PosterSkeleton({required this.colors});

  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 132,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: NextEpShimmerBox(
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
          ),
          SizedBox(height: 8),
          NextEpShimmerBox(
            height: 12,
            width: 100,
            borderRadius: BorderRadius.all(Radius.circular(6)),
          ),
          SizedBox(height: 6),
          NextEpShimmerBox(
            height: 10,
            width: 52,
            borderRadius: BorderRadius.all(Radius.circular(6)),
          ),
        ],
      ),
    );
  }
}

class _MissingCredentialsNotice extends StatelessWidget {
  const _MissingCredentialsNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  kDebugMode
                      ? Icons.vpn_key_outlined
                      : Icons.cloud_off_rounded,
                  size: 36,
                  color: colors.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  kDebugMode
                      ? 'TMDB API Key Required'
                      : 'Catalog Unavailable',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  kDebugMode
                      ? 'Run NextEp with --dart-define-from-file=config/env.dev.json to load live movies and TV shows from TMDB.'
                      : 'Could not reach the movie & TV catalog right now. Please check your connection and try again.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
