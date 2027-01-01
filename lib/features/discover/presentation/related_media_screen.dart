import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/metadata/models/media_models.dart';
import 'widgets/poster_card.dart';

/// Full-screen paginated grid of recommended / related movies or TV shows.
class RelatedMediaScreen extends ConsumerStatefulWidget {
  const RelatedMediaScreen({
    required this.sourceTitle,
    required this.mediaType,
    required this.externalId,
    this.initialItems = const [],
    super.key,
  });

  final String sourceTitle;
  final MediaType mediaType;
  final String externalId;
  final List<MediaSummary> initialItems;

  @override
  ConsumerState<RelatedMediaScreen> createState() => _RelatedMediaScreenState();
}

class _RelatedMediaScreenState extends ConsumerState<RelatedMediaScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<MediaSummary> _items = [];
  final Set<String> _seenKeys = {};

  int _nextPage = 1;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.initialItems.isNotEmpty) {
      for (final item in widget.initialItems) {
        if (_seenKeys.add(item.key)) {
          _items.add(item);
        }
      }
      _isInitialLoading = false;
      // Fetch full page 1 (initialItems from detail is trimmed to 12) cleanly on demand.
      _nextPage = 1;
      unawaited(_loadPage(silentAppend: true));
    } else {
      unawaited(_loadPage(reset: true));
    }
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

  Future<void> _loadPage({
    bool reset = false,
    bool silentAppend = false,
  }) async {
    if (!reset && (_isLoadingMore || !_hasMore)) return;

    final pageToLoad = reset ? 1 : _nextPage;
    setState(() {
      if (reset) {
        _isInitialLoading = true;
        _error = null;
      } else if (!silentAppend) {
        _isLoadingMore = true;
      }
    });

    try {
      final fetched =
          await ref.read(metadataRepositoryProvider).getRecommendations(
                mediaType: widget.mediaType,
                externalId: widget.externalId,
                page: pageToLoad,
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
        _hasMore = fetched.isNotEmpty && (added > 0 || silentAppend);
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
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('More Like This', style: TextStyle(fontSize: 18)),
            Text(
              widget.sourceTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: _isInitialLoading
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
                          onPressed: () => unawaited(_loadPage(reset: true)),
                          child: const Text('RELOAD'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _loadPage(reset: true),
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                                isFavorite: tracked?.isFavorite ?? false,
                                trackedStatus: tracked?.status,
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
                              bottom: 32 + MediaQuery.paddingOf(context).bottom,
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
                            height: 24 + MediaQuery.paddingOf(context).bottom,
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}
