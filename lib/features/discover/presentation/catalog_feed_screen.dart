import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/metadata/models/media_models.dart';
import 'widgets/poster_card.dart';

/// Full-screen paginated poster grid for any Explore category (e.g., Trending Movies, Upcoming Movies).
class CatalogFeedScreen extends ConsumerStatefulWidget {
  const CatalogFeedScreen({
    required this.feed,
    this.initialUpcomingWindow = UpcomingWindow.all,
    super.key,
  });

  final CatalogFeedType feed;
  final UpcomingWindow initialUpcomingWindow;

  @override
  ConsumerState<CatalogFeedScreen> createState() => _CatalogFeedScreenState();
}

class _CatalogFeedScreenState extends ConsumerState<CatalogFeedScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<MediaSummary> _items = [];
  final Set<String> _seenKeys = {};

  late UpcomingWindow _upcomingWindow;
  int _nextPage = 1;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;

  bool get _isUpcomingMovies => widget.feed == CatalogFeedType.upcomingMovies;

  @override
  void initState() {
    super.initState();
    _upcomingWindow = widget.initialUpcomingWindow;
    _scrollController.addListener(_onScroll);
    unawaited(_loadPage(reset: true));
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _isLoadingMore || _isInitialLoading) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 320) {
      unawaited(_loadPage());
    }
  }

  void _selectWindow(UpcomingWindow window) {
    if (_upcomingWindow == window) return;
    setState(() => _upcomingWindow = window);
    unawaited(_loadPage(reset: true));
  }

  Future<void> _loadPage({
    bool reset = false,
    bool forceRefresh = false,
  }) async {
    if (!reset && (_isLoadingMore || !_hasMore)) return;

    final pageToLoad = reset ? 1 : _nextPage;
    final activeWindow = _upcomingWindow;
    setState(() {
      if (reset) {
        _isInitialLoading = true;
        _error = null;
      } else {
        _isLoadingMore = true;
      }
    });

    try {
      final repo = ref.read(metadataRepositoryProvider);
      final fetched = _isUpcomingMovies
          ? await repo.getUpcomingMovies(
              activeWindow,
              page: pageToLoad,
              forceRefresh: forceRefresh,
            )
          : await repo.getCatalogFeed(
              widget.feed,
              page: pageToLoad,
              forceRefresh: forceRefresh,
            );
      if (!mounted || (_isUpcomingMovies && activeWindow != _upcomingWindow)) {
        return;
      }

      setState(() {
        if (reset) {
          _items.clear();
          _seenKeys.clear();
          _nextPage = 1;
          _hasMore = true;
        }
        var added = 0;
        for (final item in fetched) {
          if (_seenKeys.add(item.key)) {
            _items.add(item);
            added++;
          }
        }
        _nextPage = pageToLoad + 1;
        _hasMore = fetched.isNotEmpty && added > 0;
        _isInitialLoading = false;
        _isLoadingMore = false;
        _error = null;
      });
    } on MetadataException catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitialLoading = false;
        _isLoadingMore = false;
        if (_items.isEmpty) {
          _error = e.message;
        } else {
          _hasMore = false;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isInitialLoading = false;
        _isLoadingMore = false;
        if (_items.isEmpty) {
          _error = 'Loading failed.';
        } else {
          _hasMore = false;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final libraryShows = ref.watch(libraryShowsProvider).value ?? const <Show>[];
    final trackedMap = <String, Show>{
      for (final show in libraryShows)
        '${show.source.storageKey}:${show.mediaType.storageKey}:${show.externalId}':
            show,
    };

    return Scaffold(
      appBar: AppBar(title: Text(widget.feed.label)),
      body: Column(
        children: [
          if (_isUpcomingMovies)
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                itemCount: UpcomingWindow.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final window = UpcomingWindow.values[index];
                  return ChoiceChip(
                    label: Text(window.label),
                    selected: _upcomingWindow == window,
                    onSelected: (_) => _selectWindow(window),
                  );
                },
              ),
            ),
          Expanded(
            child: _isInitialLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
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
                                _error!,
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
                                onPressed: () => unawaited(
                                  _loadPage(reset: true, forceRefresh: true),
                                ),
                                child: const Text('RELOAD'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _items.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _isUpcomingMovies
                                    ? 'No upcoming movies found for ${_upcomingWindow.label}.'
                                    : 'No titles available right now.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () =>
                                _loadPage(reset: true, forceRefresh: true),
                            child: CustomScrollView(
                              controller: _scrollController,
                              slivers: [
                                SliverPadding(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                                        final item = _items[index];
                                        final tracked = trackedMap[item.key];
                                        return PosterCard(
                                          item: item,
                                          width: double.infinity,
                                          isTracked: tracked != null,
                                          isFavorite:
                                              tracked?.isFavorite ?? false,
                                          trackedStatus: tracked?.status,
                                          showExactReleaseDate:
                                              _isUpcomingMovies,
                                          onTap: () => context.push(
                                            AppRoutes.mediaDetailPath(
                                              mediaType: item.mediaType,
                                              externalId: item.externalId,
                                            ),
                                          ),
                                        );
                                      },
                                      childCount: _items.length,
                                    ),
                                  ),
                                ),
                                if (_isLoadingMore)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        top: 8,
                                        bottom: 32 +
                                            MediaQuery.paddingOf(context)
                                                .bottom,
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
      ),
    );
  }
}
