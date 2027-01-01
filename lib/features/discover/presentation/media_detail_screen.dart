import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/celebrations/celebration_sound_service.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/metadata/models/media_models.dart';
import '../../../core/metadata/tmdb/tmdb_image_config.dart';
import '../../../core/widgets/nextep_motion.dart';
import '../../../core/widgets/nextep_shimmer.dart';
import '../../../core/widgets/nextep_toast.dart';
import '../../tracking/data/favorite_nudge_provider.dart';
import '../../tracking/data/tracking_providers.dart';
import '../../tracking/presentation/widgets/release_reminder_banner.dart';
import 'related_media_screen.dart';
import 'trailer_player_screen.dart';
import 'widgets/poster_card.dart';

/// Displays movie or TV show metadata, trailers, cast, origin country & studio info,
/// watch list controls, recommendations, and (for TV series) expandable seasons.
class MediaDetailScreen extends ConsumerStatefulWidget {
  const MediaDetailScreen({
    required this.mediaType,
    required this.externalId,
    super.key,
  });

  final MediaType mediaType;
  final String externalId;

  @override
  ConsumerState<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

class _MediaDetailScreenState extends ConsumerState<MediaDetailScreen> {
  bool _isMutatingLibrary = false;

  Future<void> _addToWishlist(MediaDetail detail) async {
    setState(() => _isMutatingLibrary = true);
    try {
      await ref.read(metadataRepositoryProvider).addOrSyncToLibrary(
            detail,
            initialStatus: ShowStatus.wishlist,
          );
      if (mounted) {
        NextEpToast.show(
          context,
          message: 'Added "${detail.summary.title}" to Wishlist',
          icon: Icons.bookmark_added_rounded,
          bottomOffset: 24,
        );
      }
    } catch (e) {
      if (mounted) {
        NextEpToast.show(
          context,
          message: 'Could not save title: $e',
          icon: Icons.error_outline_rounded,
          bottomOffset: 24,
        );
      }
    } finally {
      if (mounted) setState(() => _isMutatingLibrary = false);
    }
  }

  Future<void> _markDirectlyWatched(MediaDetail detail) async {
    setState(() => _isMutatingLibrary = true);
    try {
      final isSeries = detail.summary.mediaType == MediaType.tv;
      final localId =
          await ref.read(metadataRepositoryProvider).addOrSyncToLibrary(
                detail,
                initialStatus: ShowStatus.completed,
                markAllAiredWatched: isSeries,
              );
      if (!mounted) return;
      triggerCelebration(
        context,
        ref,
        intensity: isSeries
            ? CelebrationIntensity.grand
            : CelebrationIntensity.standard,
      );
      NextEpToast.show(
        context,
        message: isSeries
            ? 'Completed "${detail.summary.title}"!'
            : 'Marked "${detail.summary.title}" watched',
        icon: Icons.celebration_rounded,
        bottomOffset: 24,
        actionLabel: 'Undo',
        onAction: () =>
            ref.read(metadataRepositoryProvider).removeFromLibrary(localId),
      );
    } catch (e) {
      if (mounted) {
        NextEpToast.show(
          context,
          message: 'Could not mark watched: $e',
          icon: Icons.error_outline_rounded,
          bottomOffset: 24,
        );
      }
    } finally {
      if (mounted) setState(() => _isMutatingLibrary = false);
    }
  }

  Future<void> _toggleFavorite({
    required MediaDetail? detail,
    required Show? trackedShow,
  }) async {
    if (_isMutatingLibrary) return;
    final repo = ref.read(metadataRepositoryProvider);
    final nudgeCtrl = ref.read(favoriteNudgeControllerProvider.notifier);

    if (trackedShow != null) {
      final nextFav = !trackedShow.isFavorite;
      await repo.setFavorite(trackedShow.localId, isFavorite: nextFav);
      final showKey =
          '${trackedShow.source.storageKey}:${trackedShow.mediaType.storageKey}:${trackedShow.externalId}';
      if (nextFav) {
        await nudgeCtrl.recordFavorited(showKey);
      } else {
        await nudgeCtrl.clearFavorited(showKey);
      }
      if (mounted) {
        NextEpToast.show(
          context,
          message: nextFav
              ? 'Added "${trackedShow.title}" to Favorites'
              : 'Removed "${trackedShow.title}" from Favorites',
          icon: nextFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          bottomOffset: 24,
        );
      }
      return;
    }

    if (detail == null) return;
    setState(() => _isMutatingLibrary = true);
    try {
      // Favoriting an untracked title saves it to Wishlist + Favorite (NOT Completed).
      await repo.addOrSyncToLibrary(
        detail,
        initialStatus: ShowStatus.wishlist,
        initialFavorite: true,
      );
      await nudgeCtrl.recordFavorited(detail.summary.key);
      if (mounted) {
        NextEpToast.show(
          context,
          message: 'Favorited "${detail.summary.title}" & saved to Wishlist',
          icon: Icons.favorite_rounded,
          bottomOffset: 24,
        );
      }
    } finally {
      if (mounted) setState(() => _isMutatingLibrary = false);
    }
  }

  Future<void> _removeFromLibrary(Show tracked) async {
    setState(() => _isMutatingLibrary = true);
    try {
      await ref
          .read(metadataRepositoryProvider)
          .removeFromLibrary(tracked.localId);
      final showKey =
          '${tracked.source.storageKey}:${tracked.mediaType.storageKey}:${tracked.externalId}';
      await ref
          .read(favoriteNudgeControllerProvider.notifier)
          .clearFavorited(showKey);
      if (mounted) {
        NextEpToast.show(
          context,
          message: 'Removed "${tracked.title}" from your library',
          icon: Icons.delete_outline_rounded,
          bottomOffset: 24,
        );
      }
    } finally {
      if (mounted) setState(() => _isMutatingLibrary = false);
    }
  }

  void _openVideo(MediaDetail detail, MediaVideo video) {
    // Push on root navigator so fullscreen trailer playback hides the bottom nav bar.
    Navigator.of(context, rootNavigator: true).push(
      NextEpMotion.slideFadeRoute<void>(
        TrailerPlayerScreen(
          title: detail.summary.title,
          initialVideo: video,
          playlist: detail.videos,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailKey = (
      mediaType: widget.mediaType,
      externalId: widget.externalId,
    );
    final externalKey = (
      source: MediaSource.tmdb,
      externalId: widget.externalId,
    );

    final asyncDetail = ref.watch(mediaDetailProvider(detailKey));
    final trackedShow = ref.watch(trackedShowProvider(externalKey)).value;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          asyncDetail.value?.summary.title ??
              (widget.mediaType == MediaType.movie ? 'Movie' : 'TV Show'),
        ),
      ),
      body: asyncDetail.when(
        loading: () => const MediaDetailShimmerSkeleton(),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error is MetadataException
                      ? error.message
                      : 'Failed to load details.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () =>
                      ref.invalidate(mediaDetailProvider(detailKey)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (detail) => _DetailBody(
          detail: detail,
          trackedShow: trackedShow,
          isMutating: _isMutatingLibrary,
          onToggleFavorite: () => _toggleFavorite(
            detail: detail,
            trackedShow: trackedShow,
          ),
          onAddToWishlist: () => _addToWishlist(detail),
          onMarkWatched: () => _markDirectlyWatched(detail),
          onRemove:
              trackedShow == null ? null : () => _removeFromLibrary(trackedShow),
          onStatusChanged: trackedShow == null
              ? null
              : (status) async {
                  final previous = trackedShow.status;
                  final repo = ref.read(metadataRepositoryProvider);
                  await repo.updateStatus(trackedShow.localId, status);
                  if (status == ShowStatus.completed &&
                      trackedShow.mediaType == MediaType.tv) {
                    await repo.markAllAiredWatched(trackedShow.localId);
                  }
                  if (!context.mounted) return;
                  if (status == ShowStatus.completed &&
                      previous != ShowStatus.completed) {
                    final isSeries = trackedShow.mediaType == MediaType.tv;
                    triggerCelebration(
                      context,
                      ref,
                      intensity: isSeries
                          ? CelebrationIntensity.grand
                          : CelebrationIntensity.standard,
                    );
                    NextEpToast.show(
                      context,
                      message: isSeries
                          ? 'Completed ${trackedShow.title}!'
                          : 'Marked "${trackedShow.title}" watched',
                      icon: Icons.celebration_rounded,
                      bottomOffset: 24,
                      actionLabel: 'Undo',
                      onAction: () =>
                          repo.updateStatus(trackedShow.localId, previous),
                    );
                  }
                },
          onPlayVideo: (video) => _openVideo(detail, video),
          onOpenRecommendation: (item) => context.push(
            AppRoutes.mediaDetailPath(
              mediaType: item.mediaType,
              externalId: item.externalId,
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({
    required this.detail,
    required this.trackedShow,
    required this.isMutating,
    required this.onToggleFavorite,
    required this.onAddToWishlist,
    required this.onMarkWatched,
    required this.onRemove,
    required this.onStatusChanged,
    required this.onPlayVideo,
    required this.onOpenRecommendation,
  });

  final MediaDetail detail;
  final Show? trackedShow;
  final bool isMutating;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToWishlist;
  final VoidCallback onMarkWatched;
  final VoidCallback? onRemove;
  final ValueChanged<ShowStatus>? onStatusChanged;
  final ValueChanged<MediaVideo> onPlayVideo;
  final ValueChanged<MediaSummary> onOpenRecommendation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = detail.summary;
    final libraryShows = ref.watch(libraryShowsProvider).value ?? const <Show>[];
    final trackedMap = <String, Show>{
      for (final show in libraryShows)
        '${show.source.storageKey}:${show.mediaType.storageKey}:${show.externalId}':
            show,
    };
    final backdropUrl = TmdbImageConfig.backdropUrl(summary.backdropPath);
    final posterUrl = TmdbImageConfig.posterUrl(summary.posterPath);
    final regularSeasons =
        detail.seasons.where((s) => s.seasonNumber > 0).toList();
    final primaryTrailer = detail.primaryTrailer;

    final infoRows = <({IconData icon, String label, String value})>[
      if (detail.originCountries.isNotEmpty)
        (
          icon: Icons.public_outlined,
          label: 'Country',
          value: detail.originCountries.join(', '),
        ),
      if (summary.releaseDate != null)
        (
          icon: Icons.calendar_today_outlined,
          label: summary.mediaType == MediaType.movie
              ? 'Release Date'
              : 'First Aired',
          value: _formatReadableDate(summary.releaseDate!),
        ),
      if (detail.creatorsOrDirectors.isNotEmpty)
        (
          icon: Icons.movie_creation_outlined,
          label: summary.mediaType == MediaType.movie ? 'Director' : 'Created By',
          value: detail.creatorsOrDirectors.join(', '),
        ),
      if (detail.spokenLanguages.isNotEmpty)
        (
          icon: Icons.translate_rounded,
          label: 'Language',
          value: detail.spokenLanguages.join(', '),
        ),
      if (detail.productionCompanies.isNotEmpty)
        (
          icon: Icons.business_outlined,
          label: summary.mediaType == MediaType.movie ? 'Studio' : 'Network',
          value: detail.productionCompanies.join(', '),
        ),
    ];

    return ListView(
      padding: EdgeInsets.only(bottom: 36 + MediaQuery.paddingOf(context).bottom),
      children: [
        if (backdropUrl != null)
          Stack(
            alignment: Alignment.center,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: NextEpBouncingImage(
                  url: backdropUrl,
                  fit: BoxFit.cover,
                  bounceWhenCached: true,
                ),
              ),
              if (primaryTrailer != null)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xDD182120),
                      foregroundColor: const Color(0xFFEEF5F5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    onPressed: () => onPlayVideo(primaryTrailer),
                    icon: const Icon(
                      Icons.play_arrow_rounded,
                      color: Color(0xFF9BC4BE),
                    ),
                    label: const Text('Play Trailer'),
                  ),
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (posterUrl != null)
                    NextEpBouncingImage(
                      url: posterUrl,
                      width: 96,
                      height: 144,
                      fit: BoxFit.cover,
                      borderRadius: BorderRadius.circular(12),
                      bounceWhenCached: true,
                      initialDelay: const Duration(milliseconds: 60),
                    ),
                  if (posterUrl != null) const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                summary.title,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _DetailFavoriteButton(
                              isFavorite: trackedShow?.isFavorite ?? false,
                              shouldPulseOnEnter: trackedShow == null,
                              enabled: !isMutating,
                              onTap: onToggleFavorite,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (summary.releaseYear != null)
                              Text(
                                '${summary.releaseYear}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            if (detail.runtimeMinutes != null &&
                                detail.runtimeMinutes! > 0)
                              Text(
                                '• ${detail.runtimeMinutes}m',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            if (detail.statusText != null)
                              Text(
                                '• ${detail.statusText}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                        if (summary.voteAverage != null &&
                            summary.voteAverage! > 0) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 16,
                                  color: colors.onPrimaryContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${summary.voteAverage!.toStringAsFixed(1)} (${_formatVoteCount(summary.voteCount)} ratings)',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.onPrimaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (detail.genres.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: detail.genres
                      .map(
                        (genre) => Chip(
                          label: Text(genre),
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 16),
              if (trackedShow == null)
                _UntrackedActionRow(
                  isMutating: isMutating,
                  isUnreleased: isMediaDetailUnreleased(detail),
                  onAddToWishlist: onAddToWishlist,
                  onMarkWatched: onMarkWatched,
                )
              else if (isMediaDetailUnreleased(detail))
                _TrackedUpcomingCard(
                  mediaType: summary.mediaType,
                  releaseDate: summary.releaseDate,
                  statusText: detail.statusText,
                  isMutating: isMutating,
                  onRemove: onRemove,
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<ShowStatus>(
                            initialValue: trackedShow!.status,
                            decoration: const InputDecoration(
                              labelText: 'Status',
                              isDense: true,
                            ),
                            items: ShowStatus.values
                                .map(
                                  (status) => DropdownMenuItem(
                                    value: status,
                                    child: Text(status.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) onStatusChanged?.call(value);
                            },
                          ),
                        ),
                        if (trackedShow!.status != ShowStatus.completed) ...[
                          const SizedBox(width: 6),
                          IconButton.filledTonal(
                            tooltip: 'Mark as Watched',
                            onPressed: isMutating
                                ? null
                                : () =>
                                    onStatusChanged?.call(ShowStatus.completed),
                            icon: const Icon(Icons.check_rounded),
                          ),
                        ],
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Remove from library',
                          onPressed: isMutating ? null : onRemove,
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              if (summary.mediaType == MediaType.tv &&
                  !isMediaDetailUnreleased(detail)) ...[
                if (resolveTvNextReleaseSummary(detail) case final nextRelease?)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _NextTvReleaseStrip(summary: nextRelease),
                  ),
              ],
              if (trackedShow != null &&
                  !isMediaDetailUnreleased(detail) &&
                  summary.mediaType == MediaType.tv &&
                  trackedShow!.status != ShowStatus.dropped &&
                  isContinuingProductionStatus(detail.statusText)) ...[
                const SizedBox(height: 10),
                const ReleaseReminderBanner(
                  mediaType: MediaType.tv,
                  compact: true,
                ),
              ],
              if (detail.tagline != null) ...[
                const SizedBox(height: 16),
                Text(
                  detail.tagline!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              if (summary.overview.isNotEmpty) ...[
                const SizedBox(height: 12),
                NextEpFadeSlideIn(
                  delay: const Duration(milliseconds: 80),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Overview',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        summary.overview,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
              if (infoRows.isNotEmpty || detail.cast.isNotEmpty) ...[
                const SizedBox(height: 22),
                NextEpFadeSlideIn(
                  delay: const Duration(milliseconds: 140),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Details',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Card(
                        child: Column(
                          children: [
                            for (var i = 0; i < infoRows.length; i++) ...[
                              if (i > 0) const Divider(),
                              ListTile(
                                dense: true,
                                leading: Icon(
                                  infoRows[i].icon,
                                  size: 20,
                                  color: colors.primary,
                                ),
                                title: Text(
                                  infoRows[i].label,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                subtitle: Text(
                                  infoRows[i].value,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                    color: colors.onSurface,
                                  ),
                                ),
                              ),
                            ],
                            if (detail.cast.isNotEmpty) ...[
                              if (infoRows.isNotEmpty) const Divider(),
                              _StarringDetailsRow(
                                stars: detail.cast.take(4).toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (detail.videos.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Trailers & Videos',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 168,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: detail.videos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final video = detail.videos[index];
                      return _TrailerCard(
                        video: video,
                        onTap: () => onPlayVideo(video),
                      );
                    },
                  ),
                ),
              ],
              if (detail.cast.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Cast',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 184,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: detail.cast.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      return _CastMemberCard(member: detail.cast[index]);
                    },
                  ),
                ),
              ],
              if (summary.mediaType == MediaType.tv &&
                  regularSeasons.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Seasons (${regularSeasons.length})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < regularSeasons.length; i++) ...[
                        if (i > 0) const Divider(),
                        _SeasonExpansionTile(
                          detail: detail,
                          externalId: summary.externalId,
                          season: regularSeasons[i],
                          trackedShowLocalId: trackedShow?.localId,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (detail.recommendations.isNotEmpty) ...[
                const SizedBox(height: 24),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    Navigator.of(context).push(
                      NextEpMotion.slideFadeRoute<void>(
                        RelatedMediaScreen(
                          sourceTitle: summary.title,
                          mediaType: summary.mediaType,
                          externalId: summary.externalId,
                          initialItems: detail.recommendations,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'More Like This',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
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
                const SizedBox(height: 8),
                SizedBox(
                  height: 248,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: detail.recommendations.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final rec = detail.recommendations[index];
                      final tracked = trackedMap[rec.key];
                      return PosterCard(
                        item: rec,
                        width: 124,
                        isTracked: tracked != null,
                        isFavorite: tracked?.isFavorite ?? false,
                        trackedStatus: tracked?.status,
                        onTap: () => onOpenRecommendation(rec),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static String _formatVoteCount(int count) {
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}k';
    }
    return '$count';
  }
}

class _TrailerCard extends StatelessWidget {
  const _TrailerCard({
    required this.video,
    required this.onTap,
  });

  final MediaVideo video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final thumbUrl = TmdbImageConfig.youtubeThumbnailUrl(video.key);

    return SizedBox(
      width: 224,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.outline),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    NextEpBouncingImage(
                      url: thumbUrl,
                      fit: BoxFit.cover,
                      bounceWhenCached: true,
                      fallbackIcon: Icons.play_circle_outline_rounded,
                    ),
                    const ColoredBox(color: Color(0x3D182120)),
                    Center(
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          color: Color(0xD9182120),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Color(0xFF9BC4BE),
                          size: 26,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC182120),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          video.type.toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFFEEF5F5),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              video.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarringDetailsRow extends StatelessWidget {
  const _StarringDetailsRow({required this.stars});

  final List<CastMember> stars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.people_outline_rounded,
              size: 20,
              color: colors.primary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Starring',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final star in stars)
                      _StarringActorChip(member: star),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StarringActorChip extends StatelessWidget {
  const _StarringActorChip({required this.member});

  final CastMember member;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final profileUrl = TmdbImageConfig.profileUrl(member.profilePath);

    return Container(
      padding: const EdgeInsets.fromLTRB(3, 3, 10, 3),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: colors.outline.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipOval(
            child: Container(
              width: 26,
              height: 26,
              color: colors.primaryContainer,
              child: profileUrl != null
                  ? Image.network(
                      profileUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.person_outline_rounded,
                        size: 16,
                        color: colors.onPrimaryContainer,
                      ),
                    )
                  : Icon(
                      Icons.person_outline_rounded,
                      size: 16,
                      color: colors.onPrimaryContainer,
                    ),
            ),
          ),
          const SizedBox(width: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CastMemberCard extends StatelessWidget {
  const _CastMemberCard({required this.member});

  final CastMember member;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final profileUrl = TmdbImageConfig.profileUrl(member.profilePath);

    return SizedBox(
      width: 102,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 102,
            height: 120,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.outline),
            ),
            child: profileUrl != null
                ? NextEpBouncingImage(
                    url: profileUrl,
                    fit: BoxFit.cover,
                    cacheWidth: 185,
                    bounceWhenCached: true,
                    fallbackIcon: Icons.person_outline_rounded,
                  )
                : Icon(
                    Icons.person_outline_rounded,
                    size: 32,
                    color: colors.onSurfaceVariant,
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            member.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.15,
            ),
          ),
          if (member.character.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              member.character,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailFavoriteButton extends StatefulWidget {
  const _DetailFavoriteButton({
    required this.isFavorite,
    required this.shouldPulseOnEnter,
    required this.enabled,
    required this.onTap,
  });

  final bool isFavorite;
  final bool shouldPulseOnEnter;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_DetailFavoriteButton> createState() => _DetailFavoriteButtonState();
}

class _DetailFavoriteButtonState extends State<_DetailFavoriteButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rippleController;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && widget.shouldPulseOnEnter) {
      _started = true;
      if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
        _delayTimer = Timer(const Duration(milliseconds: 220), () {
          if (mounted) {
            unawaited(_rippleController.forward());
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isFav = widget.isFavorite;

    return Tooltip(
      message: isFav ? 'Remove from favorites' : 'Add to favorites',
      child: SizedBox(
        width: 48,
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (widget.shouldPulseOnEnter)
              AnimatedBuilder(
                animation: _rippleController,
                builder: (context, _) {
                  final t = _rippleController.value;
                  if (t <= 0.0 || t >= 1.0) return const SizedBox.shrink();

                  final r1 = (t / 0.72).clamp(0.0, 1.0);
                  final r2 = ((t - 0.28) / 0.72).clamp(0.0, 1.0);

                  return Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      if (r1 > 0 && r1 < 1)
                        Transform.scale(
                          scale: 0.92 + Curves.easeOutCubic.transform(r1) * 0.78,
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.primary.withValues(
                                alpha: (1.0 - r1) * 0.22,
                              ),
                              border: Border.all(
                                color: colors.primary.withValues(
                                  alpha: (1.0 - r1) * 0.65,
                                ),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      if (r2 > 0 && r2 < 1)
                        Transform.scale(
                          scale: 0.92 + Curves.easeOutCubic.transform(r2) * 0.95,
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colors.primary.withValues(
                                  alpha: (1.0 - r2) * 0.45,
                                ),
                                width: 1.6,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            Material(
              color: isFav ? colors.primary : colors.primaryContainer,
              shape: CircleBorder(
                side: BorderSide(
                  color: colors.primary.withValues(alpha: isFav ? 1.0 : 0.65),
                  width: 1.2,
                ),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                splashColor: colors.primary.withValues(alpha: 0.28),
                onTap: widget.enabled ? widget.onTap : null,
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, anim) =>
                        ScaleTransition(scale: anim, child: child),
                    child: Icon(
                      isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      key: ValueKey(isFav),
                      size: 21,
                      color: isFav ? colors.onPrimary : colors.primary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackedUpcomingCard extends StatelessWidget {
  const _TrackedUpcomingCard({
    required this.mediaType,
    required this.releaseDate,
    required this.statusText,
    required this.isMutating,
    required this.onRemove,
  });

  final MediaType mediaType;
  final DateTime? releaseDate;
  final String? statusText;
  final bool isMutating;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subtitle = releaseDate != null
        ? 'Releases ${_formatReadableDate(releaseDate!.toLocal())} • Unlocks on release day'
        : '${statusText ?? 'Upcoming'} • Release date TBA';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Card(
          color: colors.primaryContainer.withValues(alpha: 0.45),
          child: ListTile(
            leading: Icon(Icons.event_available_rounded, color: colors.primary),
            title: Text(
              'In Your Wishlist • Upcoming',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            trailing: IconButton(
              tooltip: 'Remove from Wishlist',
              onPressed: isMutating ? null : onRemove,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ReleaseReminderBanner(mediaType: mediaType, compact: true),
      ],
    );
  }
}

class _UntrackedActionRow extends StatefulWidget {
  const _UntrackedActionRow({
    required this.isMutating,
    required this.isUnreleased,
    required this.onAddToWishlist,
    required this.onMarkWatched,
  });

  final bool isMutating;
  final bool isUnreleased;
  final VoidCallback onAddToWishlist;
  final VoidCallback onMarkWatched;

  @override
  State<_UntrackedActionRow> createState() => _UntrackedActionRowState();
}

class _UntrackedActionRowState extends State<_UntrackedActionRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _inviteController;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _inviteController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
        _delayTimer = Timer(const Duration(milliseconds: 260), () {
          if (mounted) {
            unawaited(_inviteController.forward());
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _inviteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: _inviteController,
      builder: (context, child) {
        final t = _inviteController.value;
        // Brief gentle Seafoam halo ripple inviting the user to pick a list.
        final glowAlpha = (t > 0.0 && t < 1.0)
            ? (1.0 - Curves.easeOutCubic.transform(t)) * 0.36
            : 0.0;
        final spread = (t > 0.0 && t < 1.0)
            ? Curves.easeOutCubic.transform(t) * 6.0
            : 0.0;

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: glowAlpha > 0.01
                ? [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: glowAlpha),
                      blurRadius: 12 + spread * 1.4,
                      spreadRadius: spread * 0.45,
                    ),
                  ]
                : null,
          ),
          child: child,
        );
      },
      child: widget.isUnreleased
          ? SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.isMutating ? null : widget.onAddToWishlist,
                icon: widget.isMutating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.bookmark_add_outlined),
                label: Text(
                  widget.isMutating
                      ? 'Adding to Wishlist...'
                      : 'Add to Wishlist (Upcoming)',
                ),
              ),
            )
          : Row(
              children: [
                Expanded(
                  child: NextEpPressScale(
                    pressedScale: 0.96,
                    enableHaptic: true,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                        side: BorderSide(color: colors.primary),
                      ),
                      onPressed:
                          widget.isMutating ? null : widget.onAddToWishlist,
                      icon: widget.isMutating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              Icons.bookmark_add_outlined,
                              size: 19,
                              color: colors.primary,
                            ),
                      label: const Text('Wishlist'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: NextEpPressScale(
                    pressedScale: 0.96,
                    enableHaptic: true,
                    child: FilledButton.icon(
                      onPressed:
                          widget.isMutating ? null : widget.onMarkWatched,
                      icon: const Icon(Icons.check_rounded, size: 19),
                      label: const Text('Mark Watched'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SeasonExpansionTile extends ConsumerStatefulWidget {
  const _SeasonExpansionTile({
    required this.detail,
    required this.externalId,
    required this.season,
    required this.trackedShowLocalId,
  });

  final MediaDetail detail;
  final String externalId;
  final SeasonSummary season;
  final int? trackedShowLocalId;

  @override
  ConsumerState<_SeasonExpansionTile> createState() =>
      _SeasonExpansionTileState();
}

class _SeasonExpansionTileState extends ConsumerState<_SeasonExpansionTile> {
  bool _expanded = false;
  bool _isMutatingSeason = false;

  Future<void> _toggleWholeSeason(
    List<Episode> trackedEpisodes, {
    required bool markWatched,
  }) async {
    if (_isMutatingSeason) return;
    final repo = ref.read(metadataRepositoryProvider);
    final showLocalId = widget.trackedShowLocalId;

    // Untracked TV show: auto-add & mark the chosen season watched in 1 tap!
    if (showLocalId == null) {
      if (!markWatched) return;
      setState(() => _isMutatingSeason = true);
      try {
        final result = await repo.addAndMarkSeasonWatched(
          widget.detail,
          widget.season.seasonNumber,
        );
        if (!mounted) return;
        triggerCelebration(
          context,
          ref,
          intensity: result.completedWholeSeries
              ? CelebrationIntensity.grand
              : CelebrationIntensity.standard,
        );
        NextEpToast.show(
          context,
          message: result.completedWholeSeries
              ? 'Series completed! Marked ${widget.season.name} watched'
              : 'Added show & marked ${widget.season.name} watched',
          icon: Icons.celebration_rounded,
          bottomOffset: 24,
        );
      } finally {
        if (mounted) setState(() => _isMutatingSeason = false);
      }
      return;
    }

    if (trackedEpisodes.isEmpty) return;

    final snapshot = trackedEpisodes
        .map(
          (ep) => (
            localId: ep.localId,
            watched: ep.watched,
            watchedAt: ep.watchedAt,
          ),
        )
        .toList();

    await repo.setSeasonWatched(
      showLocalId: showLocalId,
      seasonNumber: widget.season.seasonNumber,
      watched: markWatched,
    );

    if (!mounted) return;
    var completesWholeSeries = false;
    if (markWatched) {
      final allShowEpisodes =
          ref.read(trackedEpisodesProvider(showLocalId)).value ??
              const <Episode>[];
      final regularEpisodes =
          allShowEpisodes.where((e) => e.seasonNumber > 0).toList();
      final seasonIds = trackedEpisodes.map((e) => e.localId).toSet();
      completesWholeSeries = regularEpisodes.isNotEmpty &&
          regularEpisodes.every(
            (e) => e.watched || seasonIds.contains(e.localId),
          );

      triggerCelebration(
        context,
        ref,
        intensity: completesWholeSeries
            ? CelebrationIntensity.grand
            : CelebrationIntensity.standard,
      );
    }

    NextEpToast.show(
      context,
      message: markWatched
          ? (completesWholeSeries
              ? 'Series completed! Marked ${widget.season.name} watched'
              : 'Marked ${widget.season.name} watched (${trackedEpisodes.length} eps)')
          : 'Marked ${widget.season.name} unwatched',
      icon: markWatched ? Icons.celebration_rounded : Icons.undo_rounded,
      actionLabel: 'Undo',
      bottomOffset: 24,
      onAction: () => repo.restoreEpisodesWatchState(snapshot),
    );
  }

  Future<void> _markRemoteEpisodeWatched(EpisodeSummary ep) async {
    if (_isMutatingSeason) return;
    setState(() => _isMutatingSeason = true);
    try {
      final repo = ref.read(metadataRepositoryProvider);
      final result = await repo.addAndMarkEpisodeWatched(
        widget.detail,
        seasonNumber: ep.seasonNumber,
        episodeNumber: ep.episodeNumber,
      );
      if (!mounted) return;
      if (result.completedWholeSeries || result.completedSeason) {
        triggerCelebration(
          context,
          ref,
          intensity: result.completedWholeSeries
              ? CelebrationIntensity.grand
              : CelebrationIntensity.standard,
        );
      }
      final code =
          'S${ep.seasonNumber.toString().padLeft(2, '0')}E${ep.episodeNumber.toString().padLeft(2, '0')}';
      NextEpToast.show(
        context,
        message: result.completedWholeSeries
            ? 'Series completed! All episodes watched'
            : result.completedSeason
                ? '${widget.season.name} completed!'
                : 'Added show & marked $code watched',
        icon: (result.completedWholeSeries || result.completedSeason)
            ? Icons.celebration_rounded
            : Icons.check_circle_rounded,
        bottomOffset: 24,
      );
    } finally {
      if (mounted) setState(() => _isMutatingSeason = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final trackedEpisodes = widget.trackedShowLocalId != null
        ? ref
                .watch(trackedEpisodesProvider(widget.trackedShowLocalId!))
                .value
                ?.where((e) => e.seasonNumber == widget.season.seasonNumber)
                .toList() ??
            const <Episode>[]
        : const <Episode>[];

    final airedTracked =
        trackedEpisodes.where((e) => !isAirDateUnreleased(e.airDate)).toList();
    final isUnannouncedSeason =
        widget.season.episodeCount == 0 && widget.season.airDate == null;
    final seasonNotAiredYet = trackedEpisodes.isNotEmpty
        ? airedTracked.isEmpty
        : (isUnannouncedSeason || isAirDateUnreleased(widget.season.airDate));

    final watchedCount = airedTracked.where((e) => e.watched).length;
    final airedCount = airedTracked.length;
    final totalCount = trackedEpisodes.length;
    final allWatched = airedCount > 0 && watchedCount == airedCount;
    final someWatched = watchedCount > 0 && watchedCount < airedCount;
    final checkboxValue = allWatched ? true : (someWatched ? null : false);

    final subtitleText = seasonNotAiredYet
        ? (widget.season.airDate != null
            ? 'Upcoming • Airs ${_formatReadableDate(widget.season.airDate!.toLocal())}'
            : 'Upcoming • Release date TBA')
        : totalCount > 0
            ? '$watchedCount / $airedCount aired watched'
                '${totalCount > airedCount ? ' (${totalCount - airedCount} upcoming)' : ''}'
                '${widget.season.airDate != null ? ' • ${widget.season.airDate!.year}' : ''}'
            : '${widget.season.episodeCount} episodes'
                '${widget.season.airDate != null ? ' • ${widget.season.airDate!.year}' : ''}';

    return ExpansionTile(
      leading: _isMutatingSeason
          ? const SizedBox(
              width: 24,
              height: 24,
              child: Padding(
                padding: EdgeInsets.all(2),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : seasonNotAiredYet
              ? Tooltip(
                  message: 'Not aired yet',
                  child: Icon(
                    Icons.schedule_rounded,
                    color: colors.onSurfaceVariant,
                    size: 22,
                  ),
                )
              : Checkbox(
                  tristate: airedCount > 0,
                  value: checkboxValue,
                  onChanged: (_) => _toggleWholeSeason(
                    airedTracked,
                    markWatched: !allWatched,
                  ),
                ),
      title: Text(widget.season.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            subtitleText,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          if (airedCount > 0) ...[
            const SizedBox(height: 6),
            NextEpAnimatedProgressBar(
              value: watchedCount / airedCount,
              minHeight: 4,
            ),
          ],
        ],
      ),
      onExpansionChanged: (open) => setState(() => _expanded = open),
      children: [
        if (!_expanded)
          const SizedBox.shrink()
        else if (trackedEpisodes.isNotEmpty) ...[
          if (airedCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _toggleWholeSeason(
                    airedTracked,
                    markWatched: !allWatched,
                  ),
                  icon: Icon(
                    allWatched
                        ? Icons.remove_done_rounded
                        : Icons.done_all_rounded,
                    size: 18,
                  ),
                  label: Text(
                    allWatched
                        ? 'Mark Season Unwatched'
                        : airedCount < totalCount
                            ? 'Mark Aired Watched ($airedCount)'
                            : 'Mark All Watched',
                  ),
                ),
              ),
            ),
          ...trackedEpisodes.map(
            (ep) {
              final unaired = isAirDateUnreleased(ep.airDate);
              if (unaired) {
                return ListTile(
                  dense: true,
                  title: Text(
                    'E${ep.episodeNumber.toString().padLeft(2, '0')} • ${ep.title}',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  subtitle: Text(
                    'Airs ${_formatIsoDate(ep.airDate!)}',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  trailing: Icon(
                    Icons.schedule_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                );
              }
              return CheckboxListTile(
                value: ep.watched,
                onChanged: (checked) async {
                  if (checked == null) return;
                  final repo = ref.read(metadataRepositoryProvider);
                  await repo.setEpisodeWatched(
                    ep.localId,
                    watched: checked,
                    showLocalId: widget.trackedShowLocalId,
                  );
                  if (!context.mounted) return;
                  if (checked && watchedCount + 1 == airedCount) {
                    final showLocalId = widget.trackedShowLocalId;
                    var completesSeries = false;
                    if (showLocalId != null) {
                      final allShowEpisodes = ref
                              .read(trackedEpisodesProvider(showLocalId))
                              .value ??
                          const <Episode>[];
                      final regular = allShowEpisodes
                          .where((e) => e.seasonNumber > 0)
                          .toList();
                      completesSeries = regular.isNotEmpty &&
                          regular.every(
                            (e) => e.watched || e.localId == ep.localId,
                          );
                    }
                    triggerCelebration(
                      context,
                      ref,
                      intensity: completesSeries
                          ? CelebrationIntensity.grand
                          : CelebrationIntensity.standard,
                    );
                    NextEpToast.show(
                      context,
                      message: completesSeries
                          ? 'Series completed! All episodes watched'
                          : '${widget.season.name} completed! All $airedCount aired episodes watched',
                      icon: Icons.celebration_rounded,
                      actionLabel: 'Undo',
                      bottomOffset: 24,
                      onAction: () =>
                          repo.setEpisodeWatched(ep.localId, watched: false),
                    );
                  }
                },
                title: Text(
                  'E${ep.episodeNumber.toString().padLeft(2, '0')} • ${ep.title}',
                ),
                subtitle: ep.airDate != null
                    ? Text(_formatIsoDate(ep.airDate!))
                    : null,
                dense: true,
              );
            },
          ),
        ] else if (isUnannouncedSeason)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Episodes haven\'t been announced yet.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
            ),
          )
        else
          _RemoteSeasonEpisodeList(
            externalId: widget.externalId,
            seasonNumber: widget.season.seasonNumber,
            isMutating: _isMutatingSeason,
            onCheckEpisode: _markRemoteEpisodeWatched,
          ),
      ],
    );
  }
}

class _RemoteSeasonEpisodeList extends ConsumerWidget {
  const _RemoteSeasonEpisodeList({
    required this.externalId,
    required this.seasonNumber,
    required this.isMutating,
    required this.onCheckEpisode,
  });

  final String externalId;
  final int seasonNumber;
  final bool isMutating;
  final ValueChanged<EpisodeSummary> onCheckEpisode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final asyncEpisodes = ref.watch(
      seasonEpisodesProvider(
        (externalId: externalId, seasonNumber: seasonNumber),
      ),
    );

    return asyncEpisodes.when(
      loading: () => const SeasonEpisodesShimmerSkeleton(),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          err is MetadataException ? err.message : 'Could not load episodes.',
        ),
      ),
      data: (episodes) => Column(
        children: episodes.map((ep) {
          final unaired = isAirDateUnreleased(ep.airDate);
          if (unaired) {
            return ListTile(
              dense: true,
              title: Text(
                'E${ep.episodeNumber.toString().padLeft(2, '0')} • ${ep.title}',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              subtitle: Text(
                'Airs ${_formatIsoDate(ep.airDate!)}',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              trailing: Icon(
                Icons.schedule_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            );
          }
          return CheckboxListTile(
            dense: true,
            value: false,
            onChanged: isMutating
                ? null
                : (checked) {
                    if (checked == true) onCheckEpisode(ep);
                  },
            title: Text(
              'E${ep.episodeNumber.toString().padLeft(2, '0')} • ${ep.title}',
            ),
            subtitle: ep.airDate != null
                ? Text(_formatIsoDate(ep.airDate!))
                : null,
          );
        }).toList(),
      ),
    );
  }
}

/// Top-of-page summary of the next upcoming episode or season for a TV show.
class TvNextReleaseSummary {
  const TvNextReleaseSummary({
    required this.title,
    required this.subtitle,
    required this.hasExactDate,
  });

  final String title;
  final String subtitle;
  final bool hasExactDate;
}

/// Computes the top-of-page next episode / next season summary for a TV show.
///
/// Returns `null` for movies, completely unreleased shows (which already have
/// a dedicated upcoming card), and ended/canceled shows with no future release.
TvNextReleaseSummary? resolveTvNextReleaseSummary(
  MediaDetail detail, {
  DateTime? now,
}) {
  if (detail.summary.mediaType != MediaType.tv ||
      isMediaDetailUnreleased(detail, now: now)) {
    return null;
  }

  final nextEp = detail.nextEpisodeToAir;
  if (nextEp != null) {
    final code =
        'S${nextEp.seasonNumber.toString().padLeft(2, '0')}E${nextEp.episodeNumber.toString().padLeft(2, '0')}';
    final epTitle = nextEp.title.trim();
    final hasCustomTitle =
        epTitle.isNotEmpty && epTitle != 'Episode ${nextEp.episodeNumber}';
    if (nextEp.airDate != null) {
      final dateText = formatExactReleaseDate(nextEp.airDate!, now: now);
      final countdown = formatReleaseCountdown(nextEp.airDate!, now: now);
      return TvNextReleaseSummary(
        title: 'Next Episode • $code',
        subtitle: hasCustomTitle
            ? '$epTitle • $dateText • $countdown'
            : 'Airs $dateText • $countdown',
        hasExactDate: true,
      );
    }
    return TvNextReleaseSummary(
      title: 'Next Episode • $code',
      subtitle: hasCustomTitle ? '$epTitle • Air date TBA' : 'Air date TBA',
      hasExactDate: false,
    );
  }

  final regularSeasons =
      detail.seasons.where((s) => s.seasonNumber > 0).toList();

  final datedUpcomingSeasons = regularSeasons
      .where((s) => s.airDate != null && isAirDateUnreleased(s.airDate, now: now))
      .toList()
    ..sort((a, b) => a.airDate!.compareTo(b.airDate!));
  if (datedUpcomingSeasons.isNotEmpty) {
    final nextSeason = datedUpcomingSeasons.first;
    final dateText = formatExactReleaseDate(nextSeason.airDate!, now: now);
    final countdown = formatReleaseCountdown(nextSeason.airDate!, now: now);
    return TvNextReleaseSummary(
      title: 'Next Season • ${nextSeason.name}',
      subtitle: 'Airs $dateText • $countdown',
      hasExactDate: true,
    );
  }

  final unannouncedSeasons = regularSeasons
      .where((s) => s.episodeCount == 0 && s.airDate == null)
      .toList()
    ..sort((a, b) => b.seasonNumber.compareTo(a.seasonNumber));
  if (unannouncedSeasons.isNotEmpty) {
    final nextSeason = unannouncedSeasons.first;
    return TvNextReleaseSummary(
      title: '${nextSeason.name} • Upcoming',
      subtitle: 'Release date TBA',
      hasExactDate: false,
    );
  }

  if (isContinuingProductionStatus(detail.statusText)) {
    return TvNextReleaseSummary(
      title: detail.statusText?.trim().isNotEmpty == true
          ? detail.statusText!.trim()
          : 'Returning Series',
      subtitle: 'Next season release date TBA',
      hasExactDate: false,
    );
  }

  return null;
}

class _NextTvReleaseStrip extends StatelessWidget {
  const _NextTvReleaseStrip({required this.summary});

  final TvNextReleaseSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bgColor = summary.hasExactDate
        ? colors.primaryContainer.withValues(alpha: 0.45)
        : colors.surfaceContainerHighest.withValues(alpha: 0.5);
    final borderColor = summary.hasExactDate
        ? colors.primary.withValues(alpha: 0.35)
        : colors.outlineVariant.withValues(alpha: 0.5);
    final accentColor =
        summary.hasExactDate ? colors.primary : colors.onSurfaceVariant;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(
            summary.hasExactDate
                ? Icons.upcoming_rounded
                : Icons.schedule_rounded,
            size: 20,
            color: accentColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  summary.subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _formatIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String _formatReadableDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}
