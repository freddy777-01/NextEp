import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences/preferences_provider.dart';

/// Persisted user preferences for local episode, movie, and digest notifications.
class NotificationSettings {
  const NotificationSettings({
    this.enabled = false,
    this.tvEpisodeDayBefore = true,
    this.tvEpisodeReleaseDay = true,
    this.movieWeekBefore = true,
    this.movieDayBefore = true,
    this.movieReleaseDay = true,
    this.weeklyDigest = false,
    this.releaseHour = 9,
    this.releaseMinute = 0,
    this.dayBeforeHour = 18,
    this.dayBeforeMinute = 0,
  });

  final bool enabled;
  final bool tvEpisodeDayBefore;
  final bool tvEpisodeReleaseDay;
  final bool movieWeekBefore;
  final bool movieDayBefore;
  final bool movieReleaseDay;
  final bool weeklyDigest;
  final int releaseHour;
  final int releaseMinute;
  final int dayBeforeHour;
  final int dayBeforeMinute;

  TimeOfDay get releaseTime =>
      TimeOfDay(hour: releaseHour, minute: releaseMinute);

  TimeOfDay get dayBeforeTime =>
      TimeOfDay(hour: dayBeforeHour, minute: dayBeforeMinute);

  bool get hasAnyCategoryEnabled =>
      tvEpisodeDayBefore ||
      tvEpisodeReleaseDay ||
      movieWeekBefore ||
      movieDayBefore ||
      movieReleaseDay ||
      weeklyDigest;

  int get enabledTypeCount => [
        tvEpisodeDayBefore,
        tvEpisodeReleaseDay,
        movieWeekBefore,
        movieDayBefore,
        movieReleaseDay,
        weeklyDigest,
      ].where((v) => v).length;

  NotificationSettings copyWith({
    bool? enabled,
    bool? tvEpisodeDayBefore,
    bool? tvEpisodeReleaseDay,
    bool? movieWeekBefore,
    bool? movieDayBefore,
    bool? movieReleaseDay,
    bool? weeklyDigest,
    int? releaseHour,
    int? releaseMinute,
    int? dayBeforeHour,
    int? dayBeforeMinute,
  }) {
    return NotificationSettings(
      enabled: enabled ?? this.enabled,
      tvEpisodeDayBefore: tvEpisodeDayBefore ?? this.tvEpisodeDayBefore,
      tvEpisodeReleaseDay: tvEpisodeReleaseDay ?? this.tvEpisodeReleaseDay,
      movieWeekBefore: movieWeekBefore ?? this.movieWeekBefore,
      movieDayBefore: movieDayBefore ?? this.movieDayBefore,
      movieReleaseDay: movieReleaseDay ?? this.movieReleaseDay,
      weeklyDigest: weeklyDigest ?? this.weeklyDigest,
      releaseHour: releaseHour ?? this.releaseHour,
      releaseMinute: releaseMinute ?? this.releaseMinute,
      dayBeforeHour: dayBeforeHour ?? this.dayBeforeHour,
      dayBeforeMinute: dayBeforeMinute ?? this.dayBeforeMinute,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'tvEpisodeDayBefore': tvEpisodeDayBefore,
        'tvEpisodeReleaseDay': tvEpisodeReleaseDay,
        'movieWeekBefore': movieWeekBefore,
        'movieDayBefore': movieDayBefore,
        'movieReleaseDay': movieReleaseDay,
        'weeklyDigest': weeklyDigest,
        'releaseHour': releaseHour,
        'releaseMinute': releaseMinute,
        'dayBeforeHour': dayBeforeHour,
        'dayBeforeMinute': dayBeforeMinute,
      };

  factory NotificationSettings.fromJson(Map<String, dynamic> json) {
    // Backward-compatible fallback for Phase 3.5 persisted settings.
    final legacyDayBefore = json['notifyDayBefore'] as bool? ?? true;
    final legacyReleaseDay = json['notifyOnReleaseDay'] as bool? ?? true;

    return NotificationSettings(
      enabled: json['enabled'] as bool? ?? false,
      tvEpisodeDayBefore:
          json['tvEpisodeDayBefore'] as bool? ?? legacyDayBefore,
      tvEpisodeReleaseDay:
          json['tvEpisodeReleaseDay'] as bool? ?? legacyReleaseDay,
      movieWeekBefore: json['movieWeekBefore'] as bool? ?? true,
      movieDayBefore: json['movieDayBefore'] as bool? ?? legacyDayBefore,
      movieReleaseDay: json['movieReleaseDay'] as bool? ?? legacyReleaseDay,
      weeklyDigest: json['weeklyDigest'] as bool? ?? false,
      releaseHour: (json['releaseHour'] as num?)?.toInt() ?? 9,
      releaseMinute: (json['releaseMinute'] as num?)?.toInt() ?? 0,
      dayBeforeHour: (json['dayBeforeHour'] as num?)?.toInt() ?? 18,
      dayBeforeMinute: (json['dayBeforeMinute'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NotificationSettings &&
        other.enabled == enabled &&
        other.tvEpisodeDayBefore == tvEpisodeDayBefore &&
        other.tvEpisodeReleaseDay == tvEpisodeReleaseDay &&
        other.movieWeekBefore == movieWeekBefore &&
        other.movieDayBefore == movieDayBefore &&
        other.movieReleaseDay == movieReleaseDay &&
        other.weeklyDigest == weeklyDigest &&
        other.releaseHour == releaseHour &&
        other.releaseMinute == releaseMinute &&
        other.dayBeforeHour == dayBeforeHour &&
        other.dayBeforeMinute == dayBeforeMinute;
  }

  @override
  int get hashCode => Object.hash(
        enabled,
        tvEpisodeDayBefore,
        tvEpisodeReleaseDay,
        movieWeekBefore,
        movieDayBefore,
        movieReleaseDay,
        weeklyDigest,
        releaseHour,
        releaseMinute,
        dayBeforeHour,
        dayBeforeMinute,
      );
}

class NotificationSettingsController extends Notifier<NotificationSettings> {
  static const String storageKey = 'nextep_notification_settings';

  @override
  NotificationSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const NotificationSettings();
    }
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return NotificationSettings.fromJson(map);
    } catch (_) {
      return const NotificationSettings();
    }
  }

  Future<void> update(NotificationSettings next) async {
    if (state == next) return;
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(storageKey, jsonEncode(next.toJson()));
  }

  Future<void> setEnabled(bool enabled) =>
      update(state.copyWith(enabled: enabled));

  Future<void> setTvEpisodeDayBefore(bool value) =>
      update(state.copyWith(tvEpisodeDayBefore: value));

  Future<void> setTvEpisodeReleaseDay(bool value) =>
      update(state.copyWith(tvEpisodeReleaseDay: value));

  Future<void> setMovieWeekBefore(bool value) =>
      update(state.copyWith(movieWeekBefore: value));

  Future<void> setMovieDayBefore(bool value) =>
      update(state.copyWith(movieDayBefore: value));

  Future<void> setMovieReleaseDay(bool value) =>
      update(state.copyWith(movieReleaseDay: value));

  Future<void> setWeeklyDigest(bool value) =>
      update(state.copyWith(weeklyDigest: value));

  Future<void> setReleaseTime(TimeOfDay time) => update(
        state.copyWith(releaseHour: time.hour, releaseMinute: time.minute),
      );

  Future<void> setDayBeforeTime(TimeOfDay time) => update(
        state.copyWith(dayBeforeHour: time.hour, dayBeforeMinute: time.minute),
      );
}

final notificationSettingsProvider =
    NotifierProvider<NotificationSettingsController, NotificationSettings>(
  NotificationSettingsController.new,
);
