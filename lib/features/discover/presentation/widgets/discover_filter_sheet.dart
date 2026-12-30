import 'package:flutter/material.dart';

import '../../../../core/database/tables/shows_table.dart';
import '../../../../core/metadata/models/discover_filter.dart';
import '../../../../core/metadata/models/media_genres.dart';

/// Opens NextEp's clean, progressive-disclosure Explore filter sheet.
/// Returns the updated [DiscoverFilter] when applied, or `null` if dismissed.
Future<DiscoverFilter?> showDiscoverFilterSheet(
  BuildContext context, {
  required DiscoverFilter initialFilter,
}) {
  return showModalBottomSheet<DiscoverFilter>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => DiscoverFilterSheetContent(initialFilter: initialFilter),
  );
}

class DiscoverFilterSheetContent extends StatefulWidget {
  const DiscoverFilterSheetContent({
    required this.initialFilter,
    super.key,
  });

  final DiscoverFilter initialFilter;

  @override
  State<DiscoverFilterSheetContent> createState() =>
      _DiscoverFilterSheetContentState();
}

class _DiscoverFilterSheetContentState
    extends State<DiscoverFilterSheetContent> {
  late DiscoverFilter _draft;
  bool _showAllGenres = false;

  static const _topGenreKeys = [
    'action',
    'comedy',
    'drama',
    'scifi',
    'thriller',
    'animation',
  ];

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilter;
    // Automatically expand genre list if user already selected a non-top genre.
    if (_draft.genreKeys.any((k) => !_topGenreKeys.contains(k))) {
      _showAllGenres = true;
    }
  }

  int get _advancedActiveCount {
    var count = 0;
    if (_draft.languageCode != null) count++;
    if (_draft.mediaType == MediaType.movie &&
        _draft.movieRuntime != MovieRuntimeFilter.any) {
      count++;
    }
    if (_draft.mediaType == MediaType.tv &&
        _draft.tvSeriesStatus != TvSeriesStatusFilter.any) {
      count++;
    }
    if (_draft.hideTracked) count++;
    return count;
  }

  Future<void> _pickCustomYear() async {
    final currentYear = DateTime.now().year;
    final years = List<int>.generate(currentYear - 1949, (i) => currentYear - i);
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Choose Release Year'),
        children: [
          SizedBox(
            width: 260,
            height: 320,
            child: ListView.builder(
              itemCount: years.length,
              itemBuilder: (_, index) {
                final year = years[index];
                final isSelected = _draft.customYear == year;
                return ListTile(
                  dense: true,
                  title: Text(
                    '$year',
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(dialogContext).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(dialogContext).pop(year),
                );
              },
            ),
          ),
        ],
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _draft = _draft.copyWith(
          releaseEra: ReleaseEra.customYear,
          customYear: selected,
          clearYearRange: true,
        );
      });
    }
  }

  Future<void> _pickYearRange() async {
    final currentYear = DateTime.now().year;
    final years = List<int>.generate(currentYear - 1949, (i) => currentYear - i);
    var fromYear = (_draft.startYear ?? (currentYear - 5)).clamp(1950, currentYear);
    var toYear = (_draft.endYear ?? currentYear).clamp(1950, currentYear);
    if (fromYear > toYear) {
      final tmp = fromYear;
      fromYear = toYear;
      toYear = tmp;
    }

    final picked = await showDialog<({int start, int end})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          return AlertDialog(
            title: const Text('Release Year Interval'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$fromYear – $toYear',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                RangeSlider(
                  min: 1950,
                  max: currentYear.toDouble(),
                  divisions: currentYear - 1950,
                  values: RangeValues(fromYear.toDouble(), toYear.toDouble()),
                  labels: RangeLabels('$fromYear', '$toYear'),
                  onChanged: (values) {
                    setDialogState(() {
                      fromYear = values.start.round();
                      toYear = values.end.round();
                    });
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: fromYear,
                        decoration: const InputDecoration(
                          labelText: 'From',
                          isDense: true,
                        ),
                        items: years
                            .map(
                              (y) => DropdownMenuItem(
                                value: y,
                                child: Text('$y'),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setDialogState(() {
                            fromYear = value;
                            if (fromYear > toYear) toYear = fromYear;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: toYear,
                        decoration: const InputDecoration(
                          labelText: 'To',
                          isDense: true,
                        ),
                        items: years
                            .map(
                              (y) => DropdownMenuItem(
                                value: y,
                                child: Text('$y'),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setDialogState(() {
                            toYear = value;
                            if (toYear < fromYear) fromYear = toYear;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(
                  (start: fromYear, end: toYear),
                ),
                child: const Text('Set Interval'),
              ),
            ],
          );
        },
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        _draft = _draft.copyWith(
          releaseEra: ReleaseEra.yearRange,
          startYear: picked.start,
          endYear: picked.end,
          clearCustomYear: true,
        );
      });
    }
  }

  void _reset() {
    setState(() {
      _draft = DiscoverFilter(mediaType: _draft.mediaType, applied: false);
    });
  }

  void _apply() {
    final result = _draft.copyWith(applied: _draft.hasAnyCriteria);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final currentYear = DateTime.now().year;
    final visibleGenres = _showAllGenres
        ? MediaGenres.all
        : _topGenreKeys
            .map(MediaGenres.byKey)
            .whereType<MediaGenre>()
            .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Column(
          children: [
            // Clean header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, size: 22, color: colors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Filter Explore',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_draft.hasAnyCriteria)
                    TextButton(
                      onPressed: _reset,
                      child: const Text('Reset'),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  // 1. Media Type
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<MediaType>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<MediaType>(
                          value: MediaType.movie,
                          label: Text('Movies'),
                          icon: Icon(Icons.local_movies_outlined, size: 18),
                        ),
                        ButtonSegment<MediaType>(
                          value: MediaType.tv,
                          label: Text('TV Shows'),
                          icon: Icon(Icons.tv_outlined, size: 18),
                        ),
                      ],
                      selected: {_draft.mediaType},
                      onSelectionChanged: (selection) {
                        if (selection.isEmpty) return;
                        setState(() {
                          _draft = _draft.copyWith(mediaType: selection.first);
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. Sort By
                  const _FilterHeading('Sort By'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: DiscoverSortOption.values.map((option) {
                      return ChoiceChip(
                        label: Text(option.label),
                        selected: _draft.sortBy == option,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) =>
                            setState(() => _draft = _draft.copyWith(sortBy: option)),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // 3. Genres (compact with + More expander)
                  const _FilterHeading('Genres'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final genre in visibleGenres)
                        FilterChip(
                          label: Text(genre.label),
                          selected: _draft.genreKeys.contains(genre.key),
                          visualDensity: VisualDensity.compact,
                          onSelected: (selected) {
                            final next = {..._draft.genreKeys};
                            if (selected) {
                              next.add(genre.key);
                            } else {
                              next.remove(genre.key);
                            }
                            setState(() => _draft = _draft.copyWith(genreKeys: next));
                          },
                        ),
                      ActionChip(
                        label: Text(_showAllGenres ? 'Less' : '+ More'),
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            setState(() => _showAllGenres = !_showAllGenres),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 4. Minimum Rating
                  const _FilterHeading('Minimum Rating'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final rating in <double?>[null, 6.5, 7.0, 8.0])
                        ChoiceChip(
                          label: Text(
                            rating == null ? 'Any' : '★ ${rating.toStringAsFixed(1)}+',
                          ),
                          selected: _draft.minRating == rating,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() {
                            _draft = rating == null
                                ? _draft.copyWith(clearMinRating: true)
                                : _draft.copyWith(minRating: rating);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 5. Release Year / Era
                  const _FilterHeading('Release Year'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Any'),
                        selected: _draft.releaseEra == ReleaseEra.any,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(
                          () => _draft = _draft.copyWith(
                            releaseEra: ReleaseEra.any,
                            clearCustomYear: true,
                            clearYearRange: true,
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: Text('$currentYear'),
                        selected: _draft.releaseEra == ReleaseEra.thisYear,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(
                          () => _draft = _draft.copyWith(
                            releaseEra: ReleaseEra.thisYear,
                            clearCustomYear: true,
                            clearYearRange: true,
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('2020s'),
                        selected: _draft.releaseEra == ReleaseEra.twenties,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(
                          () => _draft = _draft.copyWith(
                            releaseEra: ReleaseEra.twenties,
                            clearCustomYear: true,
                            clearYearRange: true,
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('2010s'),
                        selected: _draft.releaseEra == ReleaseEra.tens,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(
                          () => _draft = _draft.copyWith(
                            releaseEra: ReleaseEra.tens,
                            clearCustomYear: true,
                            clearYearRange: true,
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Classic'),
                        selected: _draft.releaseEra == ReleaseEra.classic,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(
                          () => _draft = _draft.copyWith(
                            releaseEra: ReleaseEra.classic,
                            clearCustomYear: true,
                            clearYearRange: true,
                          ),
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.calendar_today_outlined, size: 15),
                        label: Text(
                          _draft.releaseEra == ReleaseEra.customYear &&
                                  _draft.customYear != null
                              ? '${_draft.customYear}'
                              : 'Pick Year',
                        ),
                        backgroundColor:
                            _draft.releaseEra == ReleaseEra.customYear
                                ? colors.primaryContainer
                                : null,
                        visualDensity: VisualDensity.compact,
                        onPressed: _pickCustomYear,
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.date_range_outlined, size: 15),
                        label: Text(
                          _draft.releaseEra == ReleaseEra.yearRange &&
                                  _draft.releasePeriodLabel() != null
                              ? _draft.releasePeriodLabel()!
                              : 'Year Range',
                        ),
                        backgroundColor:
                            _draft.releaseEra == ReleaseEra.yearRange
                                ? colors.primaryContainer
                                : null,
                        visualDensity: VisualDensity.compact,
                        onPressed: _pickYearRange,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 6. Progressive disclosure: More Filters (collapsed by default)
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      initiallyExpanded: _advancedActiveCount > 0,
                      title: Text(
                        _advancedActiveCount > 0
                            ? 'More Filters ($_advancedActiveCount)'
                            : 'More Filters',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        _draft.mediaType == MediaType.movie
                            ? 'Language, runtime & library'
                            : 'Language, series status & library',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      childrenPadding:
                          const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Language
                        const _FilterHeading('Language'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ChoiceChip(
                              label: const Text('Any'),
                              selected: _draft.languageCode == null,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => setState(
                                () => _draft =
                                    _draft.copyWith(clearLanguageCode: true),
                              ),
                            ),
                            for (final lang in DiscoverLanguage.common)
                              ChoiceChip(
                                label: Text(lang.label),
                                selected: _draft.languageCode == lang.code,
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => setState(
                                  () => _draft = _draft.copyWith(
                                    languageCode: lang.code,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Type-specific section
                        if (_draft.mediaType == MediaType.movie) ...[
                          const _FilterHeading('Runtime'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: MovieRuntimeFilter.values.map((option) {
                              return ChoiceChip(
                                label: Text(option.label),
                                selected: _draft.movieRuntime == option,
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => setState(
                                  () => _draft = _draft.copyWith(
                                    movieRuntime: option,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ] else ...[
                          const _FilterHeading('Series Status'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: TvSeriesStatusFilter.values.map((option) {
                              return ChoiceChip(
                                label: Text(option.label),
                                selected: _draft.tvSeriesStatus == option,
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => setState(
                                  () => _draft = _draft.copyWith(
                                    tvSeriesStatus: option,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: 12),

                        // Hide already tracked local filter
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text('Hide Already in My Library'),
                          subtitle: const Text(
                            'Only show titles not in your Wishlist, Watching, or Watched lists',
                          ),
                          value: _draft.hideTracked,
                          onChanged: (value) => setState(
                            () => _draft = _draft.copyWith(hideTracked: value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.paddingOf(context).bottom + 14,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _apply,
                  child: Text(
                    _draft.hasAnyCriteria
                        ? 'Apply Filters (${_draft.activeCount})'
                        : 'Clear Filters',
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterHeading extends StatelessWidget {
  const _FilterHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );
  }
}
