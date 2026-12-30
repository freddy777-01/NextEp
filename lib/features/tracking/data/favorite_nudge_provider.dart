import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/preferences/preferences_provider.dart';
import 'tracking_providers.dart';

enum FavoriteNudgeReason {
  /// A favorited upcoming title is now released and ready to watch.
  newlyReleased,

  /// A favorited title has been waiting unstarted in Wishlist for 5+ days.
  waitingInWishlist,

  /// A favorited TV series was started but still has unwatched aired episodes.
  continueWatching,
}

class FavoriteNudgeItem {
  const FavoriteNudgeItem({
    required this.show,
    required this.reason,
    required this.message,
    this.unwatchedEpisodesCount = 0,
  });

  final Show show;
  final FavoriteNudgeReason reason;
  final String message;
  final int unwatchedEpisodesCount;
}

/// Pure selector for the built-in, zero-setup "Waiting in Your Favorites" spotlight.
///
/// Surfaces at most one unwatched/unfinished favorite after a gentle [waitDuration]
/// (default 5 days) or immediately when a favorited upcoming movie reaches release day,
/// while honoring a 7-day automatic cooldown whenever the user taps "Later".
FavoriteNudgeItem? selectFavoriteNudge({
  required List<Show> shows,
  required List<Episode> episodes,
  required MediaType mediaType,
  required DateTime now,
  DateTime? snoozedUntil,
  Map<String, DateTime> favoritedAtByKey = const {},
  Duration waitDuration = const Duration(days: 5),
}) {
  if (snoozedUntil != null && now.isBefore(snoozedUntil)) {
    return null;
  }

  final todayStart = DateTime(now.year, now.month, now.day);
  final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
  final episodesByShow = <int, List<Episode>>{};
  for (final ep in episodes) {
    (episodesByShow[ep.showLocalId] ??= []).add(ep);
  }

  final candidates = <FavoriteNudgeItem>[];

  for (final show in shows) {
    if (show.mediaType != mediaType) continue;
    if (!show.isFavorite) continue;
    if (show.status == ShowStatus.completed ||
        show.status == ShowStatus.dropped) {
      continue;
    }

    final showKey =
        '${show.source.storageKey}:${show.mediaType.storageKey}:${show.externalId}';
    final favAt = (favoritedAtByKey[showKey] ?? show.lastSyncedAt)?.toLocal();

    if (mediaType == MediaType.movie) {
      // Never nudge about movies that haven't released yet.
      if (isMovieUnreleased(show, now: now)) continue;

      final release = show.releaseDate?.toLocal();
      final newlyReleased = release != null &&
          !release.isAfter(todayEnd) &&
          ((favAt != null && release.isAfter(favAt)) ||
              todayStart.difference(
                    DateTime(release.year, release.month, release.day),
                  ) <=
                  const Duration(days: 14));

      if (newlyReleased) {
        candidates.add(
          FavoriteNudgeItem(
            show: show,
            reason: FavoriteNudgeReason.newlyReleased,
            message: 'Out now — one of your favorited movies is ready to watch!',
          ),
        );
        continue;
      }

      if (favAt != null && now.difference(favAt) >= waitDuration) {
        candidates.add(
          FavoriteNudgeItem(
            show: show,
            reason: FavoriteNudgeReason.waitingInWishlist,
            message:
                'Still waiting in your favorites — ready for movie night?',
          ),
        );
      }
    } else {
      final showEps = episodesByShow[show.localId] ?? const <Episode>[];
      final regularEps = showEps.where((e) => e.seasonNumber > 0).toList();
      final airedEps = regularEps
          .where(
            (e) => e.airDate == null || !e.airDate!.toLocal().isAfter(todayEnd),
          )
          .toList();

      // Skip unreleased shows that don't have any aired episodes yet.
      if (airedEps.isEmpty) {
        final release = show.releaseDate?.toLocal();
        if (release != null && release.isAfter(todayEnd)) continue;
      }

      final unwatchedAired = airedEps.where((e) => !e.watched).toList();
      if (regularEps.isNotEmpty && unwatchedAired.isEmpty) {
        // User has caught up on all aired episodes — no nudge needed.
        continue;
      }

      final watchedAny = regularEps.any((e) => e.watched);
      final latestWatch = regularEps
          .map((e) => e.watchedAt?.toLocal())
          .whereType<DateTime>()
          .fold<DateTime?>(
            null,
            (prev, d) => prev == null || d.isAfter(prev) ? d : prev,
          );
      final referenceTime = latestWatch ?? favAt;

      if (referenceTime != null && now.difference(referenceTime) >= waitDuration) {
        candidates.add(
          FavoriteNudgeItem(
            show: show,
            reason: watchedAny
                ? FavoriteNudgeReason.continueWatching
                : FavoriteNudgeReason.waitingInWishlist,
            message: watchedAny
                ? '${unwatchedAired.length} aired ${unwatchedAired.length == 1 ? 'episode' : 'episodes'} left in your favorited series'
                : 'You favorited this series — ready to start Episode 1?',
            unwatchedEpisodesCount: unwatchedAired.length,
          ),
        );
      }
    }
  }

  if (candidates.isEmpty) return null;

  // Prioritize newly released favorites first, then gently rotate by day of year.
  candidates.sort((a, b) {
    final aNew = a.reason == FavoriteNudgeReason.newlyReleased ? 0 : 1;
    final bNew = b.reason == FavoriteNudgeReason.newlyReleased ? 0 : 1;
    if (aNew != bNew) return aNew.compareTo(bNew);
    return a.show.title.toLowerCase().compareTo(b.show.title.toLowerCase());
  });

  if (candidates.first.reason == FavoriteNudgeReason.newlyReleased) {
    return candidates.first;
  }

  final daySeed = now.difference(DateTime(now.year, 1, 1)).inDays;
  return candidates[daySeed % candidates.length];
}

class FavoriteNudgeState {
  const FavoriteNudgeState({
    this.favoritedAtByKey = const {},
    this.movieSnoozedUntil,
    this.tvSnoozedUntil,
  });

  final Map<String, DateTime> favoritedAtByKey;
  final DateTime? movieSnoozedUntil;
  final DateTime? tvSnoozedUntil;

  DateTime? snoozeFor(MediaType type) =>
      type == MediaType.movie ? movieSnoozedUntil : tvSnoozedUntil;

  FavoriteNudgeState copyWith({
    Map<String, DateTime>? favoritedAtByKey,
    DateTime? movieSnoozedUntil,
    DateTime? tvSnoozedUntil,
  }) {
    return FavoriteNudgeState(
      favoritedAtByKey: favoritedAtByKey ?? this.favoritedAtByKey,
      movieSnoozedUntil: movieSnoozedUntil ?? this.movieSnoozedUntil,
      tvSnoozedUntil: tvSnoozedUntil ?? this.tvSnoozedUntil,
    );
  }
}

class FavoriteNudgeController extends Notifier<FavoriteNudgeState> {
  static const String favoritedAtStorageKey = 'nextep_favorited_at_map';
  static const String movieSnoozeKey = 'nextep_fav_nudge_snooze_movie';
  static const String tvSnoozeKey = 'nextep_fav_nudge_snooze_tv';
  static const Duration snoozeDuration = Duration(days: 7);

  @override
  FavoriteNudgeState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final rawMap = prefs.getString(favoritedAtStorageKey);
    final parsedMap = <String, DateTime>{};
    if (rawMap != null && rawMap.isNotEmpty) {
      try {
        final decoded = Map<String, dynamic>.from(jsonDecode(rawMap) as Map);
        for (final entry in decoded.entries) {
          final dt = DateTime.tryParse(entry.value.toString());
          if (dt != null) parsedMap[entry.key] = dt;
        }
      } catch (_) {}
    }

    final movieSnooze =
        DateTime.tryParse(prefs.getString(movieSnoozeKey) ?? '');
    final tvSnooze = DateTime.tryParse(prefs.getString(tvSnoozeKey) ?? '');

    return FavoriteNudgeState(
      favoritedAtByKey: parsedMap,
      movieSnoozedUntil: movieSnooze,
      tvSnoozedUntil: tvSnooze,
    );
  }

  Future<void> recordFavorited(String showKey, {DateTime? at}) async {
    final nextMap = {...state.favoritedAtByKey, showKey: (at ?? DateTime.now().toUtc())};
    state = state.copyWith(favoritedAtByKey: nextMap);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(
      favoritedAtStorageKey,
      jsonEncode(nextMap.map((k, v) => MapEntry(k, v.toIso8601String()))),
    );
  }

  Future<void> clearFavorited(String showKey) async {
    if (!state.favoritedAtByKey.containsKey(showKey)) return;
    final nextMap = {...state.favoritedAtByKey}..remove(showKey);
    state = state.copyWith(favoritedAtByKey: nextMap);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(
      favoritedAtStorageKey,
      jsonEncode(nextMap.map((k, v) => MapEntry(k, v.toIso8601String()))),
    );
  }

  Future<void> snooze(MediaType mediaType, {DateTime? now}) async {
    final until = (now ?? DateTime.now()).add(snoozeDuration);
    final prefs = ref.read(sharedPreferencesProvider);
    if (mediaType == MediaType.movie) {
      state = state.copyWith(movieSnoozedUntil: until);
      await prefs.setString(movieSnoozeKey, until.toIso8601String());
    } else {
      state = state.copyWith(tvSnoozedUntil: until);
      await prefs.setString(tvSnoozeKey, until.toIso8601String());
    }
  }
}

final favoriteNudgeControllerProvider =
    NotifierProvider<FavoriteNudgeController, FavoriteNudgeState>(
  FavoriteNudgeController.new,
);

/// Reactive provider surfacing at most one built-in unwatched-favorite spotlight
/// for the given [MediaType] (zero user setup required).
final activeFavoriteNudgeProvider =
    Provider.family<FavoriteNudgeItem?, MediaType>((ref, mediaType) {
  final shows = ref.watch(libraryShowsProvider).value ?? const <Show>[];
  final episodes =
      ref.watch(allTrackedEpisodesProvider).value ?? const <Episode>[];
  final nudgeState = ref.watch(favoriteNudgeControllerProvider);

  return selectFavoriteNudge(
    shows: shows,
    episodes: episodes,
    mediaType: mediaType,
    now: DateTime.now(),
    snoozedUntil: nudgeState.snoozeFor(mediaType),
    favoritedAtByKey: nudgeState.favoritedAtByKey,
  );
});
