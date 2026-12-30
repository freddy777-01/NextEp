import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'update_models.dart';

enum ApkInstallLaunchResult {
  launched,
  needsPermission,
  unsupported,
}

/// Bridge to the native Android flavor updater (`DirectAppUpdater.kt`).
///
/// - In the `direct` flavor, checks install capability, opens Android's
///   "Install unknown apps" toggle for NextEp, and invokes PackageInstaller.
/// - In the `store` flavor (Google Play / Galaxy Store / Uptodown), always
///   reports `supported = false` and performs no install actions.
class AndroidApkInstaller {
  const AndroidApkInstaller({
    this._channel = const MethodChannel('com.femag.nextep/app_updater'),
  });

  final MethodChannel _channel;

  Future<UpdaterCapabilities> getCapabilities() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const UpdaterCapabilities.unsupported(channel: 'other');
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getCapabilities',
      );
      if (raw == null) {
        return const UpdaterCapabilities.unsupported();
      }
      final abis = (raw['supportedAbis'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList();
      return UpdaterCapabilities(
        supported: raw['supported'] == true,
        channel: raw['channel'] as String? ?? 'store',
        canRequestPackageInstalls: raw['canRequestPackageInstalls'] == true,
        supportedAbis: abis,
      );
    } on MissingPluginException {
      return const UpdaterCapabilities.unsupported();
    } catch (_) {
      return const UpdaterCapabilities.unsupported();
    }
  }

  Future<bool> openUnknownSourcesSettings() async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'openUnknownSourcesSettings',
      );
      return res == true;
    } catch (_) {
      return false;
    }
  }

  Future<ApkInstallLaunchResult> installApk(String filePath) async {
    try {
      final res = await _channel.invokeMethod<String>(
        'installApk',
        <String, dynamic>{'path': filePath},
      );
      return switch (res) {
        'launched' => ApkInstallLaunchResult.launched,
        'needs_permission' => ApkInstallLaunchResult.needsPermission,
        _ => ApkInstallLaunchResult.unsupported,
      };
    } on PlatformException catch (e) {
      throw UpdateException(e.message ?? 'Could not launch Android installer.');
    }
  }
}

/// Picks the best APK asset from a GitHub Release for the current Android ABIs.
///
/// Prioritizes `direct`-flavored APKs matching the device's primary ABI, then
/// `direct` universal APKs, and avoids `store`-flavored APKs whenever possible.
GitHubReleaseAsset? selectBestApkAsset(
  List<GitHubReleaseAsset> assets,
  List<String> supportedAbis,
) {
  final apks = assets
      .where((a) => a.name.toLowerCase().endsWith('.apk') && a.downloadUrl.isNotEmpty)
      .toList();
  if (apks.isEmpty) return null;

  bool isStoreApk(GitHubReleaseAsset a) =>
      a.name.toLowerCase().contains('-store-') ||
      a.name.toLowerCase().contains('_store_');
  bool isDirectApk(GitHubReleaseAsset a) =>
      a.name.toLowerCase().contains('direct');

  final preferredPool = apks.where((a) => !isStoreApk(a)).toList();
  final pool = preferredPool.isNotEmpty ? preferredPool : apks;

  // 1. Direct + matching ABI (in device ABI priority order).
  for (final abi in supportedAbis) {
    final lowerAbi = abi.toLowerCase();
    for (final asset in pool) {
      final name = asset.name.toLowerCase();
      if (isDirectApk(asset) && name.contains(lowerAbi)) {
        return asset;
      }
    }
  }

  // 2. Direct + universal.
  for (final asset in pool) {
    final name = asset.name.toLowerCase();
    if (isDirectApk(asset) && name.contains('universal')) {
      return asset;
    }
  }

  // 3. Any matching ABI in non-store pool.
  for (final abi in supportedAbis) {
    final lowerAbi = abi.toLowerCase();
    for (final asset in pool) {
      if (asset.name.toLowerCase().contains(lowerAbi)) {
        return asset;
      }
    }
  }

  // 4. Any universal APK or direct APK.
  for (final asset in pool) {
    if (asset.name.toLowerCase().contains('universal') || isDirectApk(asset)) {
      return asset;
    }
  }

  return pool.first;
}

/// Finds a checksum manifest asset (e.g., `SHA256SUMS.txt` or `checksums.sha256`).
GitHubReleaseAsset? findSha256Asset(List<GitHubReleaseAsset> assets) {
  for (final asset in assets) {
    final lower = asset.name.toLowerCase();
    if ((lower.contains('sha256') || lower.contains('checksum')) &&
        asset.downloadUrl.isNotEmpty) {
      return asset;
    }
  }
  return null;
}

/// Extracts the expected lowercase 64-char hex SHA-256 hash for [assetName]
/// from a standard `sha256sum` manifest text.
String? parseSha256ForAsset(String manifestText, String assetName) {
  final targetLower = assetName.toLowerCase();
  final lineRegex = RegExp(r'^([a-fA-F0-9]{64})\s+\*?(.+)$');

  for (final rawLine in manifestText.split(RegExp(r'\r?\n'))) {
    final match = lineRegex.firstMatch(rawLine.trim());
    if (match == null) continue;
    final hash = match.group(1)!.toLowerCase();
    final filePart = match.group(2)!.trim();
    final baseName = filePart.split('/').last.split('\\').last.toLowerCase();
    if (baseName == targetLower) {
      return hash;
    }
  }
  return null;
}
