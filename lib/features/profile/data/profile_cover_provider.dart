import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/metadata/metadata_providers.dart';
import '../../../core/preferences/preferences_provider.dart';

enum ProfileCoverMode {
  /// Automatically rotates daily through backdrops of the user's favorited titles.
  autoFavorites('auto'),

  /// Displays a specific movie or TV show backdrop pinned by the user.
  custom('custom'),

  /// Calm abstract Misty Seafoam wave canvas with no photo backdrop.
  minimal('minimal');

  const ProfileCoverMode(this.storageKey);

  final String storageKey;

  static ProfileCoverMode fromStorageKey(String? key) {
    return ProfileCoverMode.values.firstWhere(
      (m) => m.storageKey == key,
      orElse: () => ProfileCoverMode.autoFavorites,
    );
  }
}

/// Persisted cover banner and display-name preferences for the Profile hero header.
class ProfileCoverSettings {
  const ProfileCoverSettings({
    this.mode = ProfileCoverMode.autoFavorites,
    this.customTitle,
    this.customBackdropPath,
    this.customPosterPath,
    this.displayName = 'My NextEp',
  });

  final ProfileCoverMode mode;
  final String? customTitle;
  final String? customBackdropPath;
  final String? customPosterPath;
  final String displayName;

  ProfileCoverSettings copyWith({
    ProfileCoverMode? mode,
    String? customTitle,
    String? customBackdropPath,
    String? customPosterPath,
    bool clearCustomCover = false,
    String? displayName,
  }) {
    return ProfileCoverSettings(
      mode: mode ?? this.mode,
      customTitle: clearCustomCover ? null : (customTitle ?? this.customTitle),
      customBackdropPath: clearCustomCover
          ? null
          : (customBackdropPath ?? this.customBackdropPath),
      customPosterPath: clearCustomCover
          ? null
          : (customPosterPath ?? this.customPosterPath),
      displayName: displayName ?? this.displayName,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.storageKey,
        'customTitle': customTitle,
        'customBackdropPath': customBackdropPath,
        'customPosterPath': customPosterPath,
        'displayName': displayName,
      };

  factory ProfileCoverSettings.fromJson(Map<String, dynamic> json) {
    final rawName = (json['displayName'] as String?)?.trim();
    return ProfileCoverSettings(
      mode: ProfileCoverMode.fromStorageKey(json['mode'] as String?),
      customTitle: json['customTitle'] as String?,
      customBackdropPath: json['customBackdropPath'] as String?,
      customPosterPath: json['customPosterPath'] as String?,
      displayName: (rawName == null || rawName.isEmpty) ? 'My NextEp' : rawName,
    );
  }
}

class ResolvedProfileCover {
  const ResolvedProfileCover({
    required this.title,
    required this.backdropPath,
    required this.posterPath,
    required this.isAuto,
  });

  final String title;
  final String? backdropPath;
  final String? posterPath;
  final bool isAuto;

  bool get hasArtwork =>
      (backdropPath != null && backdropPath!.isNotEmpty) ||
      (posterPath != null && posterPath!.isNotEmpty);
}

/// Pure helper resolving which cover artwork should appear in the Profile hero banner.
ResolvedProfileCover? resolveProfileCover({
  required ProfileCoverSettings settings,
  required List<Show> libraryShows,
  required DateTime now,
}) {
  switch (settings.mode) {
    case ProfileCoverMode.minimal:
      return null;

    case ProfileCoverMode.custom:
      final hasArt = (settings.customBackdropPath?.isNotEmpty ?? false) ||
          (settings.customPosterPath?.isNotEmpty ?? false);
      if (!hasArt) return null;
      return ResolvedProfileCover(
        title: settings.customTitle ?? 'Custom Cover',
        backdropPath: settings.customBackdropPath,
        posterPath: settings.customPosterPath,
        isAuto: false,
      );

    case ProfileCoverMode.autoFavorites:
      final favoritesWithArt = libraryShows
          .where(
            (s) =>
                s.isFavorite &&
                ((s.backdropPath?.isNotEmpty ?? false) ||
                    (s.posterPath?.isNotEmpty ?? false)),
          )
          .toList()
        ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

      if (favoritesWithArt.isEmpty) return null;
      final daySeed = now.difference(DateTime(now.year, 1, 1)).inDays;
      final chosen = favoritesWithArt[daySeed % favoritesWithArt.length];
      return ResolvedProfileCover(
        title: chosen.title,
        backdropPath: chosen.backdropPath,
        posterPath: chosen.posterPath,
        isAuto: true,
      );
  }
}

class ProfileCoverController extends Notifier<ProfileCoverSettings> {
  static const String storageKey = 'nextep_profile_cover_settings';

  @override
  ProfileCoverSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const ProfileCoverSettings();
    }
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return ProfileCoverSettings.fromJson(map);
    } catch (_) {
      return const ProfileCoverSettings();
    }
  }

  Future<void> _save(ProfileCoverSettings next) async {
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(storageKey, jsonEncode(next.toJson()));
  }

  Future<void> setCustomCover({
    required String title,
    required String? backdropPath,
    required String? posterPath,
  }) {
    return _save(
      state.copyWith(
        mode: ProfileCoverMode.custom,
        customTitle: title,
        customBackdropPath: backdropPath,
        customPosterPath: posterPath,
      ),
    );
  }

  Future<void> setAutoFavorites() {
    return _save(
      state.copyWith(
        mode: ProfileCoverMode.autoFavorites,
        clearCustomCover: true,
      ),
    );
  }

  Future<void> setMinimalCanvas() {
    return _save(
      state.copyWith(
        mode: ProfileCoverMode.minimal,
        clearCustomCover: true,
      ),
    );
  }

  Future<void> setDisplayName(String rawName) {
    final trimmed = rawName.trim();
    return _save(
      state.copyWith(displayName: trimmed.isEmpty ? 'My NextEp' : trimmed),
    );
  }
}

final profileCoverSettingsProvider =
    NotifierProvider<ProfileCoverController, ProfileCoverSettings>(
  ProfileCoverController.new,
);

final resolvedProfileCoverProvider = Provider<ResolvedProfileCover?>((ref) {
  final settings = ref.watch(profileCoverSettingsProvider);
  final shows = ref.watch(libraryShowsProvider).value ?? const <Show>[];
  return resolveProfileCover(
    settings: settings,
    libraryShows: shows,
    now: DateTime.now(),
  );
});
