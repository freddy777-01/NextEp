import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/metadata/metadata_providers.dart';
import '../../../../core/metadata/tmdb/tmdb_image_config.dart';
import '../../../../core/widgets/nextep_toast.dart';
import '../../data/profile_cover_provider.dart';

/// Opens a visual bottom sheet to choose a favorite movie/show backdrop cover
/// (from Favorites, Library, or live TMDB search) and optionally edit display name.
Future<void> showProfileCoverPickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _ProfileCoverPickerSheet(),
  );
}

class _CoverOption {
  const _CoverOption({
    required this.title,
    required this.backdropPath,
    required this.posterPath,
    this.isFavorite = false,
  });

  final String title;
  final String? backdropPath;
  final String? posterPath;
  final bool isFavorite;

  String? get previewUrl =>
      TmdbImageConfig.backdropUrl(backdropPath, size: 'w780') ??
      TmdbImageConfig.posterUrl(posterPath, size: 'w342');
}

class _ProfileCoverPickerSheet extends ConsumerStatefulWidget {
  const _ProfileCoverPickerSheet();

  @override
  ConsumerState<_ProfileCoverPickerSheet> createState() =>
      _ProfileCoverPickerSheetState();
}

class _ProfileCoverPickerSheetState
    extends ConsumerState<_ProfileCoverPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  late final TextEditingController _nameController;
  Timer? _debounce;
  bool _isSearching = false;
  List<_CoverOption> _searchResults = const [];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: ref.read(profileCoverSettingsProvider).displayName,
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults = const [];
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_runSearch(trimmed));
    });
  }

  Future<void> _runSearch(String query) async {
    setState(() => _isSearching = true);
    try {
      final results = await ref.read(metadataRepositoryProvider).search(query);
      if (!mounted || _searchController.text.trim() != query) return;
      final options = results
          .where(
            (m) =>
                (m.backdropPath?.isNotEmpty ?? false) ||
                (m.posterPath?.isNotEmpty ?? false),
          )
          .take(12)
          .map(
            (m) => _CoverOption(
              title: m.title,
              backdropPath: m.backdropPath,
              posterPath: m.posterPath,
            ),
          )
          .toList();
      setState(() {
        _searchResults = options;
        _isSearching = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSearching = false;
          _searchResults = const [];
        });
      }
    }
  }

  Future<void> _selectCover(_CoverOption option) async {
    await ref.read(profileCoverSettingsProvider.notifier).setCustomCover(
          title: option.title,
          backdropPath: option.backdropPath,
          posterPath: option.posterPath,
        );
    if (!mounted) return;
    Navigator.of(context).pop();
    NextEpToast.show(
      context,
      message: 'Profile cover set to "${option.title}"',
      icon: Icons.photo_library_outlined,
    );
  }

  Future<void> _saveName() async {
    await ref
        .read(profileCoverSettingsProvider.notifier)
        .setDisplayName(_nameController.text);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    NextEpToast.show(
      context,
      message: 'Updated profile name',
      icon: Icons.check_circle_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final settings = ref.watch(profileCoverSettingsProvider);
    final config = ref.watch(appConfigProvider);
    final libraryShows = ref.watch(libraryShowsProvider).value ?? const <Show>[];

    final libraryOptions = libraryShows
        .where(
          (s) =>
              (s.backdropPath?.isNotEmpty ?? false) ||
              (s.posterPath?.isNotEmpty ?? false),
        )
        .toList()
      ..sort((a, b) {
        if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });

    final coverChoices = _searchController.text.trim().isNotEmpty
        ? _searchResults
        : libraryOptions
            .map(
              (s) => _CoverOption(
                title: s.title,
                backdropPath: s.backdropPath,
                posterPath: s.posterPath,
                isFavorite: s.isFavorite,
              ),
            )
            .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.80,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
              child: Row(
                children: [
                  Icon(Icons.wallpaper_rounded, color: colors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Customize Profile',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                children: [
                  // Optional display name
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _nameController,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _saveName(),
                          decoration: const InputDecoration(
                            labelText: 'Profile Name',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.tonal(
                        onPressed: _saveName,
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Quick cover modes
                  Text(
                    'Cover Style',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: const Text('Auto: Favorites'),
                        selected:
                            settings.mode == ProfileCoverMode.autoFavorites,
                        showCheckmark: false,
                        onSelected: (_) async {
                          await ref
                              .read(profileCoverSettingsProvider.notifier)
                              .setAutoFavorites();
                          if (context.mounted) {
                            Navigator.of(context).pop();
                            NextEpToast.show(
                              context,
                              message:
                                  'Profile cover rotates daily from Favorites',
                              icon: Icons.auto_awesome_rounded,
                            );
                          }
                        },
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.waves_rounded, size: 16),
                        label: const Text('Minimal Seafoam'),
                        selected: settings.mode == ProfileCoverMode.minimal,
                        showCheckmark: false,
                        onSelected: (_) async {
                          await ref
                              .read(profileCoverSettingsProvider.notifier)
                              .setMinimalCanvas();
                          if (context.mounted) {
                            Navigator.of(context).pop();
                            NextEpToast.show(
                              context,
                              message: 'Switched to Minimal Seafoam cover',
                              icon: Icons.waves_rounded,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Search any movie/show backdrop
                  if (config.hasTmdbCredentials) ...[
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search any movie or show for a cover...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  _onSearchChanged('');
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Text(
                    _searchController.text.trim().isNotEmpty
                        ? 'Search Results'
                        : 'Pick from Your Favorites & Library',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_isSearching)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (coverChoices.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          _searchController.text.trim().isNotEmpty
                              ? 'No matching covers found.'
                              : 'Favorite or save movies and TV shows to pick their artwork here — or search any title above!',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 16 / 10,
                      ),
                      itemCount: coverChoices.length,
                      itemBuilder: (context, index) {
                        final item = coverChoices[index];
                        final isSelected =
                            settings.mode == ProfileCoverMode.custom &&
                                settings.customTitle == item.title &&
                                settings.customBackdropPath ==
                                    item.backdropPath;
                        final url = item.previewUrl;

                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _selectCover(item),
                          child: Container(
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? colors.primary
                                    : colors.outline,
                                width: isSelected ? 2.5 : 1,
                              ),
                              color: colors.surfaceContainer,
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (url != null)
                                  Image.network(
                                    url,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => ColoredBox(
                                      color: colors.primaryContainer,
                                    ),
                                  ),
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0x18000000),
                                        Color(0xCC121A19),
                                      ],
                                    ),
                                  ),
                                ),
                                if (item.isFavorite)
                                  Positioned(
                                    top: 6,
                                    left: 6,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC182120),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        Icons.favorite_rounded,
                                        size: 13,
                                        color: colors.primary,
                                      ),
                                    ),
                                  ),
                                if (isSelected)
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: colors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.check_rounded,
                                        size: 13,
                                        color: colors.onPrimary,
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  left: 8,
                                  right: 8,
                                  bottom: 6,
                                  child: Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFEEF5F5),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
