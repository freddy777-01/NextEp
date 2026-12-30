import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/metadata/models/media_genres.dart';
import '../../../../core/widgets/nextep_toast.dart';
import '../../data/genre_preferences_provider.dart';

/// Opens a Misty Seafoam modal sheet for selecting favorite movie & TV genres.
Future<void> showGenrePickerSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) => const _GenrePickerSheetContent(),
  );
}

class _GenrePickerSheetContent extends ConsumerStatefulWidget {
  const _GenrePickerSheetContent();

  @override
  ConsumerState<_GenrePickerSheetContent> createState() =>
      _GenrePickerSheetContentState();
}

class _GenrePickerSheetContentState
    extends ConsumerState<_GenrePickerSheetContent> {
  late Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = {...ref.read(genrePreferencesProvider).favoriteGenreKeys};
  }

  Future<void> _save() async {
    await ref
        .read(genrePreferencesProvider.notifier)
        .setFavoriteGenres(_selected);
    if (!mounted) return;
    Navigator.of(context).pop();
    NextEpToast.show(
      context,
      message: _selected.isEmpty
          ? 'Cleared favorite genres'
          : 'Updated ${_selected.length} favorite ${_selected.length == 1 ? 'genre' : 'genres'}',
      icon: Icons.auto_awesome_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.paddingOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Favorite Genres',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_selected.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _selected.clear()),
                  child: const Text('Clear'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Pick genres you love to personalize "Movies You May Like" and "Shows You May Like" — stored locally on this device.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: MediaGenres.all.map((genre) {
                  final isSelected = _selected.contains(genre.key);
                  return FilterChip(
                    label: Text(genre.label),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selected.add(genre.key);
                        } else {
                          _selected.remove(genre.key);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _save,
              child: Text(
                _selected.isEmpty
                    ? 'Save (Use Watch List Only)'
                    : 'Save Preferences (${_selected.length})',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
