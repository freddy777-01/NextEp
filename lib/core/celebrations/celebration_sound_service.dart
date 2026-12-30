import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/celebration_overlay.dart';
import 'celebration_preferences.dart';

enum CelebrationIntensity {
  /// Used when marking a movie watched or completing a single TV season.
  standard,

  /// Used when completing an entire TV series.
  grand,
}

/// Plays NextEp's bundled celebration chimes without interrupting background music.
class CelebrationSoundService {
  CelebrationSoundService();

  static const String _popAsset = 'audio/celebration_pop.wav';
  static const String _fanfareAsset = 'audio/celebration_fanfare.wav';

  AudioPlayer? _player;
  bool _contextConfigured = false;

  /// Builds a cross-platform [AudioContext] that plays through media audio
  /// without stealing audio focus from music or podcasts.
  @visibleForTesting
  static AudioContext buildAudioContext() {
    return AudioContext(
      android: const AudioContextAndroid(
        isSpeakerphoneOn: false,
        stayAwake: false,
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.media,
        audioFocus: AndroidAudioFocus.none,
      ),
      // AVAudioSessionCategory.ambient mixes with other apps by default on iOS
      // and must not pass AVAudioSessionOptions.mixWithOthers.
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.ambient,
      ),
    );
  }

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> play(CelebrationIntensity intensity) async {
    if (!_isSupportedPlatform) return;
    try {
      final player = _player ??= AudioPlayer();
      if (!_contextConfigured) {
        await player.setAudioContext(buildAudioContext());
        _contextConfigured = true;
      }
      await player.stop();
      await player.setVolume(
        intensity == CelebrationIntensity.grand ? 0.95 : 0.85,
      );
      await player.play(
        AssetSource(
          intensity == CelebrationIntensity.grand ? _fanfareAsset : _popAsset,
        ),
      );
    } catch (e) {
      // Safe no-op in headless widget tests or when audio hardware is unavailable.
      debugPrint('CelebrationSoundService.play skipped: $e');
    }
  }

  Future<void> dispose() async {
    final player = _player;
    _player = null;
    _contextConfigured = false;
    if (player != null) {
      try {
        await player.dispose();
      } catch (_) {}
    }
  }
}

final celebrationSoundServiceProvider =
    Provider<CelebrationSoundService>((ref) {
  final service = CelebrationSoundService();
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Fires NextEp's confetti burst, haptic feedback, and celebration chime
/// according to the user's persisted [CelebrationSettings].
void triggerCelebration(
  BuildContext context,
  WidgetRef ref, {
  CelebrationIntensity intensity = CelebrationIntensity.standard,
}) {
  final settings = ref.read(celebrationSettingsProvider);
  if (settings.confettiEnabled) {
    CelebrationOverlay.show(context, intensity: intensity);
    if (intensity == CelebrationIntensity.grand) {
      unawaited(HapticFeedback.heavyImpact());
    } else {
      unawaited(HapticFeedback.mediumImpact());
    }
  }
  if (settings.soundEnabled) {
    unawaited(ref.read(celebrationSoundServiceProvider).play(intensity));
  }
}
