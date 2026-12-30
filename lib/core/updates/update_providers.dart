import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../preferences/preferences_provider.dart';
import 'android_apk_installer.dart';
import 'github_update_service.dart';
import 'update_models.dart';

final packageInfoProvider = FutureProvider<PackageInfo>((ref) async {
  return PackageInfo.fromPlatform();
});

final androidApkInstallerProvider = Provider<AndroidApkInstaller>((ref) {
  return const AndroidApkInstaller();
});

final updaterCapabilitiesProvider = FutureProvider<UpdaterCapabilities>((ref) {
  return ref.read(androidApkInstallerProvider).getCapabilities();
});

final githubUpdateServiceProvider = Provider<GitHubUpdateService>((ref) {
  return GitHubUpdateService();
});

class AppUpdateState {
  const AppUpdateState({
    this.stage = UpdateStage.idle,
    this.currentVersion,
    this.availableUpdate,
    this.bannerDismissed = false,
    this.upToDateConfirmed = false,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.downloadedApkPath,
    this.statusMessage,
    this.errorMessage,
  });

  final UpdateStage stage;
  final SemanticVersion? currentVersion;
  final AppUpdateInfo? availableUpdate;
  final bool bannerDismissed;
  final bool upToDateConfirmed;
  final int receivedBytes;
  final int totalBytes;
  final String? downloadedApkPath;
  final String? statusMessage;
  final String? errorMessage;

  bool get hasUpdate => availableUpdate != null;
  bool get showBanner => hasUpdate && !bannerDismissed;
  bool get isBusy =>
      stage == UpdateStage.checking ||
      stage == UpdateStage.downloading ||
      stage == UpdateStage.verifying ||
      stage == UpdateStage.installing;

  double? get downloadFraction {
    if (totalBytes <= 0) return null;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  AppUpdateState copyWith({
    UpdateStage? stage,
    SemanticVersion? currentVersion,
    AppUpdateInfo? availableUpdate,
    bool clearAvailableUpdate = false,
    bool? bannerDismissed,
    bool? upToDateConfirmed,
    int? receivedBytes,
    int? totalBytes,
    String? downloadedApkPath,
    bool clearDownloadedApkPath = false,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return AppUpdateState(
      stage: stage ?? this.stage,
      currentVersion: currentVersion ?? this.currentVersion,
      availableUpdate: clearAvailableUpdate
          ? null
          : (availableUpdate ?? this.availableUpdate),
      bannerDismissed: bannerDismissed ?? this.bannerDismissed,
      upToDateConfirmed: upToDateConfirmed ?? this.upToDateConfirmed,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      downloadedApkPath: clearDownloadedApkPath
          ? null
          : (downloadedApkPath ?? this.downloadedApkPath),
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AppUpdateController extends Notifier<AppUpdateState> {
  static const String lastCheckStorageKey = 'nextep_update_last_check_ms';
  static const String skippedTagStorageKey = 'nextep_update_skipped_tag';
  static const Duration autoCheckInterval = Duration(hours: 12);

  CancelToken? _downloadCancelToken;
  bool _startupCheckTriggered = false;

  @override
  AppUpdateState build() {
    ref.onDispose(() {
      _downloadCancelToken?.cancel();
    });
    return const AppUpdateState();
  }

  /// Runs silently once per app session when running the `direct` flavor and at
  /// least [autoCheckInterval] has passed since the previous automatic check.
  Future<void> checkOnStartupIfDue() async {
    if (_startupCheckTriggered) return;
    _startupCheckTriggered = true;

    final caps = await ref.read(updaterCapabilitiesProvider.future);
    if (!caps.supported) return;

    final prefs = ref.read(sharedPreferencesProvider);
    final lastMs = prefs.getInt(lastCheckStorageKey);
    if (lastMs != null) {
      final elapsed = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(lastMs));
      if (elapsed < autoCheckInterval) {
        return;
      }
    }

    await checkForUpdates(silent: true);
  }

  /// Queries GitHub Releases for a newer version.
  /// When [silent] is true, network errors and skipped tags stay hidden.
  Future<void> checkForUpdates({bool silent = false}) async {
    if (state.isBusy) return;

    final caps = await ref.read(updaterCapabilitiesProvider.future);
    if (!caps.supported) return;

    final pkg = await ref.read(packageInfoProvider.future);
    final current = SemanticVersion.tryParse(pkg.version) ??
        const SemanticVersion(major: 1, minor: 0, patch: 0);

    if (!silent) {
      state = state.copyWith(
        stage: UpdateStage.checking,
        currentVersion: current,
        clearErrorMessage: true,
        clearStatusMessage: true,
        upToDateConfirmed: false,
      );
    }

    final prefs = ref.read(sharedPreferencesProvider);
    final service = ref.read(githubUpdateServiceProvider);

    try {
      final latest = await service.fetchLatestRelease(
        supportedAbis: caps.supportedAbis,
      );
      await prefs.setInt(
        lastCheckStorageKey,
        DateTime.now().millisecondsSinceEpoch,
      );

      if (latest == null || !(latest.version > current)) {
        state = state.copyWith(
          stage: UpdateStage.idle,
          currentVersion: current,
          clearAvailableUpdate: true,
          upToDateConfirmed: !silent,
          statusMessage: !silent
              ? 'You\'re on the latest version (v$current).'
              : null,
          clearErrorMessage: true,
        );
        return;
      }

      final skippedTag = prefs.getString(skippedTagStorageKey);
      if (silent && skippedTag == latest.tagName) {
        state = state.copyWith(
          stage: UpdateStage.idle,
          currentVersion: current,
        );
        return;
      }

      state = state.copyWith(
        stage: UpdateStage.idle,
        currentVersion: current,
        availableUpdate: latest,
        bannerDismissed: false,
        upToDateConfirmed: false,
        clearStatusMessage: true,
        clearErrorMessage: true,
      );
    } on UpdateException catch (e) {
      state = state.copyWith(
        stage: UpdateStage.idle,
        currentVersion: current,
        errorMessage: silent ? null : e.message,
      );
    } catch (e) {
      state = state.copyWith(
        stage: UpdateStage.idle,
        currentVersion: current,
        errorMessage: silent ? null : 'Update check failed: $e',
      );
    }
  }

  /// Downloads the release APK with progress, verifies SHA-256, and triggers
  /// Android's native 1-tap PackageInstaller prompt.
  Future<void> downloadAndInstall() async {
    final update = state.availableUpdate;
    if (update == null || state.isBusy) return;

    final installer = ref.read(androidApkInstallerProvider);
    final caps = await installer.getCapabilities();
    if (!caps.supported) return;

    // If we already downloaded this exact APK and the user just returned from
    // granting "Install unknown apps" permission, launch installer directly!
    final cachedPath = state.downloadedApkPath;
    if (cachedPath != null && await File(cachedPath).exists()) {
      await _launchInstaller(cachedPath);
      return;
    }

    _downloadCancelToken?.cancel();
    final cancelToken = CancelToken();
    _downloadCancelToken = cancelToken;

    state = state.copyWith(
      stage: UpdateStage.downloading,
      receivedBytes: 0,
      totalBytes: update.apkAsset?.sizeBytes ?? 0,
      statusMessage: 'Downloading ${update.tagName}...',
      clearErrorMessage: true,
    );

    try {
      final service = ref.read(githubUpdateServiceProvider);
      final apkFile = await service.downloadAndVerifyApk(
        update,
        cancelToken: cancelToken,
        onProgress: (received, total) {
          state = state.copyWith(
            stage: UpdateStage.downloading,
            receivedBytes: received,
            totalBytes: total,
          );
        },
        onVerifying: () {
          state = state.copyWith(
            stage: UpdateStage.verifying,
            statusMessage: 'Verifying SHA-256 security checksum...',
          );
        },
      );

      state = state.copyWith(
        downloadedApkPath: apkFile.path,
      );
      await _launchInstaller(apkFile.path);
    } on UpdateException catch (e) {
      state = state.copyWith(
        stage: UpdateStage.idle,
        clearStatusMessage: true,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        stage: UpdateStage.idle,
        clearStatusMessage: true,
        errorMessage: 'Update failed: $e',
      );
    }
  }

  Future<void> _launchInstaller(String apkPath) async {
    state = state.copyWith(
      stage: UpdateStage.installing,
      statusMessage: 'Opening Android installer...',
      clearErrorMessage: true,
    );

    final installer = ref.read(androidApkInstallerProvider);
    final result = await installer.installApk(apkPath);

    switch (result) {
      case ApkInstallLaunchResult.launched:
        state = state.copyWith(
          stage: UpdateStage.idle,
          statusMessage: 'Tap "Update" in the Android prompt to finish.',
        );
      case ApkInstallLaunchResult.needsPermission:
        state = state.copyWith(
          stage: UpdateStage.needsPermission,
          statusMessage:
              'Allow NextEp to install updates once in Android Settings, then tap "Install Update".',
        );
      case ApkInstallLaunchResult.unsupported:
        state = state.copyWith(
          stage: UpdateStage.idle,
          errorMessage: 'In-app installation is disabled on store builds.',
        );
    }
  }

  Future<void> openInstallPermissionSettings() async {
    await ref.read(androidApkInstallerProvider).openUnknownSourcesSettings();
  }

  void cancelDownload() {
    _downloadCancelToken?.cancel('Cancelled by user');
    state = state.copyWith(
      stage: UpdateStage.idle,
      clearStatusMessage: true,
    );
  }

  void dismissBanner() {
    state = state.copyWith(bannerDismissed: true);
  }

  Future<void> skipCurrentUpdate() async {
    final tag = state.availableUpdate?.tagName;
    if (tag != null) {
      await ref
          .read(sharedPreferencesProvider)
          .setString(skippedTagStorageKey, tag);
    }
    state = state.copyWith(
      bannerDismissed: true,
      clearAvailableUpdate: true,
      clearDownloadedApkPath: true,
      clearStatusMessage: true,
    );
  }
}

final appUpdateControllerProvider =
    NotifierProvider<AppUpdateController, AppUpdateState>(
  AppUpdateController.new,
);
