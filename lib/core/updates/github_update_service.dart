import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import 'android_apk_installer.dart';
import 'update_models.dart';

/// Checks GitHub Releases for newer NextEp versions, downloads matching APKs
/// into app cache, and verifies SHA-256 checksums before installation.
class GitHubUpdateService {
  GitHubUpdateService({
    Dio? dio,
    this.owner = defaultRepoOwner,
    this.repo = defaultRepoName,
    Future<Directory> Function()? cacheDirectoryProvider,
  })  : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 45),
                headers: const {
                  'Accept': 'application/vnd.github+json',
                  'X-GitHub-Api-Version': '2022-11-28',
                  'User-Agent': 'NextEp-Android-Updater',
                },
              ),
            ),
        _cacheDirectoryProvider = cacheDirectoryProvider ?? getTemporaryDirectory;

  static const String defaultRepoOwner = 'freddy777-01';
  static const String defaultRepoName = 'NextEp';

  final Dio _dio;
  final String owner;
  final String repo;
  final Future<Directory> Function() _cacheDirectoryProvider;

  String get latestReleaseApiUrl =>
      'https://api.github.com/repos/$owner/$repo/releases/latest';

  String get releasesPageUrl => 'https://github.com/$owner/$repo/releases/latest';

  /// Fetches the latest published non-draft GitHub Release.
  /// Returns `null` when no release has been published yet (HTTP 404).
  Future<AppUpdateInfo?> fetchLatestRelease({
    List<String> supportedAbis = const [],
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        latestReleaseApiUrl,
      );
      final data = response.data;
      if (data == null) return null;

      final tagName = data['tag_name'] as String? ?? '';
      final parsedVersion = SemanticVersion.tryParse(tagName);
      if (parsedVersion == null) return null;

      final rawAssets = (data['assets'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => GitHubReleaseAsset.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      return AppUpdateInfo(
        tagName: tagName,
        version: parsedVersion,
        releaseName: (data['name'] as String?)?.trim().isNotEmpty == true
            ? (data['name'] as String).trim()
            : 'NextEp $tagName',
        releaseNotes: (data['body'] as String? ?? '').trim(),
        htmlUrl: data['html_url'] as String? ?? releasesPageUrl,
        publishedAt: DateTime.tryParse(data['published_at'] as String? ?? ''),
        apkAsset: selectBestApkAsset(rawAssets, supportedAbis),
        sha256Asset: findSha256Asset(rawAssets),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }
      if (e.response?.statusCode == 403) {
        throw const UpdateException(
          'GitHub rate limit reached. Please try again later.',
        );
      }
      throw UpdateException(
        'Could not check GitHub for updates: ${e.message ?? 'network error'}',
      );
    }
  }

  /// Downloads [update.apkAsset] into `<cache>/updates/` and verifies its
  /// SHA-256 hash when [update.sha256Asset] is provided.
  Future<File> downloadAndVerifyApk(
    AppUpdateInfo update, {
    void Function(int received, int total)? onProgress,
    void Function()? onVerifying,
    CancelToken? cancelToken,
  }) async {
    final apkAsset = update.apkAsset;
    if (apkAsset == null) {
      throw const UpdateException(
        'This release does not attach an Android APK yet.',
      );
    }

    final rootCache = await _cacheDirectoryProvider();
    final updatesDir = Directory('${rootCache.path}${Platform.pathSeparator}updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    } else {
      // Remove stale previously downloaded APKs so cache stays small.
      await for (final entity in updatesDir.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    }

    final safeName = apkAsset.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final targetFile = File('${updatesDir.path}${Platform.pathSeparator}$safeName');

    try {
      await _dio.download(
        apkAsset.downloadUrl,
        targetFile.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          onProgress?.call(
            received,
            total > 0 ? total : apkAsset.sizeBytes,
          );
        },
      );
    } on DioException catch (e) {
      if (await targetFile.exists()) {
        try {
          await targetFile.delete();
        } catch (_) {}
      }
      if (CancelToken.isCancel(e)) {
        throw const UpdateException('Download cancelled.');
      }
      throw UpdateException(
        'Could not download update APK: ${e.message ?? 'network error'}',
      );
    }

    // Verify integrity via SHA-256 if release provides a checksum file.
    if (update.sha256Asset != null) {
      onVerifying?.call();
      final expected = await _fetchExpectedSha256(
        update.sha256Asset!,
        apkAsset.name,
        cancelToken: cancelToken,
      );
      if (expected != null) {
        final actual = await computeFileSha256(targetFile);
        if (actual != expected) {
          try {
            await targetFile.delete();
          } catch (_) {}
          throw const UpdateException(
            'Security check failed: downloaded APK checksum did not match GitHub Release.',
          );
        }
      }
    }

    return targetFile;
  }

  Future<String?> _fetchExpectedSha256(
    GitHubReleaseAsset shaAsset,
    String apkFileName, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<String>(
        shaAsset.downloadUrl,
        cancelToken: cancelToken,
        options: Options(responseType: ResponseType.plain),
      );
      final body = response.data;
      if (body == null || body.isEmpty) return null;
      return parseSha256ForAsset(body, apkFileName);
    } catch (_) {
      return null;
    }
  }

  /// Streams a file through SHA-256 without loading the entire APK into RAM.
  static Future<String> computeFileSha256(File file) async {
    final sink = Sha256().newHashSink();
    await for (final chunk in file.openRead()) {
      sink.add(chunk);
    }
    sink.close();
    final digest = await sink.hash();
    return digest.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }
}
