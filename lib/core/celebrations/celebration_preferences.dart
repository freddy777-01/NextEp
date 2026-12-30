import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences/preferences_provider.dart';

/// Persisted user preferences for TV Time-inspired celebration bursts & chimes.
class CelebrationSettings {
  const CelebrationSettings({
    this.confettiEnabled = true,
    this.soundEnabled = true,
  });

  final bool confettiEnabled;
  final bool soundEnabled;

  CelebrationSettings copyWith({
    bool? confettiEnabled,
    bool? soundEnabled,
  }) {
    return CelebrationSettings(
      confettiEnabled: confettiEnabled ?? this.confettiEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'confettiEnabled': confettiEnabled,
        'soundEnabled': soundEnabled,
      };

  factory CelebrationSettings.fromJson(Map<String, dynamic> json) {
    return CelebrationSettings(
      confettiEnabled: json['confettiEnabled'] as bool? ?? true,
      soundEnabled: json['soundEnabled'] as bool? ?? true,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CelebrationSettings &&
        other.confettiEnabled == confettiEnabled &&
        other.soundEnabled == soundEnabled;
  }

  @override
  int get hashCode => Object.hash(confettiEnabled, soundEnabled);
}

class CelebrationSettingsController extends Notifier<CelebrationSettings> {
  static const String storageKey = 'nextep_celebration_settings';

  @override
  CelebrationSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const CelebrationSettings();
    }
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return CelebrationSettings.fromJson(map);
    } catch (_) {
      return const CelebrationSettings();
    }
  }

  Future<void> _save(CelebrationSettings next) async {
    if (state == next) return;
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(storageKey, jsonEncode(next.toJson()));
  }

  Future<void> setConfettiEnabled(bool enabled) =>
      _save(state.copyWith(confettiEnabled: enabled));

  Future<void> setSoundEnabled(bool enabled) =>
      _save(state.copyWith(soundEnabled: enabled));
}

final celebrationSettingsProvider =
    NotifierProvider<CelebrationSettingsController, CelebrationSettings>(
  CelebrationSettingsController.new,
);
