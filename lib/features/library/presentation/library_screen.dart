import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../tracking/presentation/widgets/tv_time_top_tabs.dart';

/// Full searchable local Library screen across TV shows and movies, opened from Profile.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({this.initialStatus, super.key});

  final ShowStatus? initialStatus;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  ShowStatus? _selectedStatus;
  bool _favoritesOnly = false;
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.initialStatus;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final showsAsync = ref.watch(libraryShowsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search tracked shows & movies...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedStatus == null && !_favoritesOnly,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() {
                    _selectedStatus = null;
                    _favoritesOnly = false;
                  }),
                ),
                const SizedBox(width: 8),
                for (final status in ShowStatus.values) ...[
                  ChoiceChip(
                    label: Text(status.label),
                    selected: _selectedStatus == status,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() {
                      _selectedStatus = status;
                      _favoritesOnly = false;
                    }),
                  ),
                  const SizedBox(width: 8),
                ],
                ChoiceChip(
                  label: const Text('Favorites'),
                  selected: _favoritesOnly,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() {
                    _selectedStatus = null;
                    _favoritesOnly = !_favoritesOnly;
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: showsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (shows) {
                final filtered = shows.where((show) {
                  if (_query.isNotEmpty &&
                      !show.title.toLowerCase().contains(_query)) {
                    return false;
                  }
                  if (_favoritesOnly && !show.isFavorite) return false;
                  if (_selectedStatus != null &&
                      show.status != _selectedStatus) {
                    return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        shows.isEmpty
                            ? 'No tracked shows or movies yet.'
                            : 'No titles match your current filter.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final show = filtered[index];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: MediaPosterThumb(
                          posterPath: show.posterPath,
                          width: 44,
                          height: 64,
                          fallbackIcon: show.mediaType == MediaType.movie
                              ? Icons.local_movies_outlined
                              : Icons.tv_outlined,
                        ),
                        title: Text(
                          show.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${show.mediaType.label} • ${show.status.label}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (show.isFavorite)
                              Icon(
                                Icons.favorite_rounded,
                                size: 18,
                                color: colors.primary,
                              ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                        onTap: () => context.push(
                          AppRoutes.mediaDetailPath(
                            mediaType: show.mediaType,
                            externalId: show.externalId,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
