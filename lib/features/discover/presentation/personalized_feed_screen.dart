import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/metadata/models/media_models.dart';
import '../data/genre_preferences_provider.dart';
import 'widgets/genre_picker_sheet.dart';
import 'widgets/poster_card.dart';

/// Full-screen paginated grid for "Movies You May Like" or "Shows You May Like".
class PersonalizedFeedScreen extends ConsumerStatefulWidget {
  const PersonalizedFeedScreen({
    required this.mediaType,
    super.key,
  });

  final MediaType mediaType;

  @override
  ConsumerState<PersonalizedFeedScreen> createState() =>
      _PersonalizedFeedScreenState();
}

class _PersonalizedFeedScreenState
    extends ConsumerState<PersonalizedFeedScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<MediaSummary> _items = [];
  final Set<String> _seenKeys = {};

  String _loadedGenreKey = '';
  int _nextPage = 1;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final profile = ref.read(resolvedTasteProfileProvider(widget.mediaType));
      _loadedGenreKey = profile.cacheKey;
      unawaited(_loadPage(genreIds: profile.tmdbIds, reset: true));
    });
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
      final profile = ref.read(resolvedTasteProfileProvider(widget.mediaType));
      unawaited(_loadPage(genreIds: profile.tmdbIds));
    }
  }

  Future<void> _loadPage({
    required List<int> genreIds,
    bool reset = false,
    bool forceRefresh = false,
  }) async {
    if (genreIds.isEmpty) {
      setState(() {
        _items.clear();
        _seenKeys.clear();
        _isInitialLoading = false;
        _isLoadingMore = false;
        _hasMore = false;
        _error = null;
      });
      return;
    }

    if (!reset && (_isLoadingMore || !_hasMore)) return;

    final pageToLoad = reset ? 1 : _nextPage;
    setState(() {
      if (reset) {
        _isInitialLoading = true;
        _error = null;
      } else {
        _isLoadingMore = true;
      }
    });

    try {
      final fetched =
          await ref.read(metadataRepositoryProvider).getPersonalizedFeed(
                mediaType: widget.mediaType,
                genreIds: genreIds,
                page: pageToLoad,
                forceRefresh: forceRefresh,
              );
      if (!mounted) return;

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
    final profile = ref.watch(resolvedTasteProfileProvider(widget.mediaType));

    // Automatically reload if user edits their favorite genres while viewing this screen.
    if (profile.cacheKey != _loadedGenreKey && !_isInitialLoading) {
      _loadedGenreKey = profile.cacheKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_loadPage(genreIds: profile.tmdbIds, reset: true));
        }
      });
    }

    final libraryShows = ref.watch(libraryShowsProvider).value ?? const <Show>[];
    final trackedKeys = {
      for (final show in libraryShows)
        '${show.source.storageKey}:${show.mediaType.storageKey}:${show.externalId}',
    };
    final visibleItems =
        _items.where((item) => !trackedKeys.contains(item.key)).toList();

    final title = widget.mediaType == MediaType.movie
        ? 'Movies You May Like'
        : 'Shows You May Like';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          TextButton.icon(
            onPressed: () => showGenrePickerSheet(context, ref),
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text('Genres'),
          ),
        ],
      ),
      body: Column(
        children: [
          if (profile.labels.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final label in profile.labels)
                    Chip(
                      label: Text(label),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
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
                                  _loadPage(
                                    genreIds: profile.tmdbIds,
                                    reset: true,
                                    forceRefresh: true,
                                  ),
                                ),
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
                                    Icons.auto_awesome_outlined,
                                    size: 40,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Pick a few favorite genres to discover new recommendations.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton(
                                    onPressed: () =>
                                        showGenrePickerSheet(context, ref),
                                    child: const Text('Choose Genres'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () => _loadPage(
                              genreIds: profile.tmdbIds,
                              reset: true,
                              forceRefresh: true,
                            ),
                            child: CustomScrollView(
                              controller: _scrollController,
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
                                        return PosterCard(
                                          item: item,
                                          width: double.infinity,
                                          onTap: () => context.push(
                                            AppRoutes.mediaDetailPath(
                                              mediaType: item.mediaType,
                                              externalId: item.externalId,
                                            ),
                                          ),
                                        );
                                      },
                                      childCount: visibleItems.length,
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
