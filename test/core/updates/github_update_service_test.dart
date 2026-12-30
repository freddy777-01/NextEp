import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/backup/backup_providers.dart';
import 'package:nextep/core/metadata/metadata_providers.dart';
import 'package:nextep/core/preferences/preferences_provider.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/core/updates/android_apk_installer.dart';
import 'package:nextep/core/updates/github_update_service.dart';
import 'package:nextep/core/updates/update_models.dart';
import 'package:nextep/core/updates/update_providers.dart';
import 'package:nextep/features/profile/presentation/profile_screen.dart';
import 'package:nextep/features/tracking/data/tracking_providers.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockGitHubAdapter implements HttpClientAdapter {
  _MockGitHubAdapter({
    required this.releaseJson,
    this.apkBytes = const [1, 2, 3, 4, 5],
    this.checksumsBody,
    this.statusCode = 200,
  });

  final Map<String, dynamic>? releaseJson;
  final List<int> apkBytes;
  final String? checksumsBody;
  final int statusCode;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.toString();
    if (path.endsWith('/releases/latest')) {
      if (statusCode != 200) {
        return ResponseBody.fromString('Not Found', statusCode);
      }
      return ResponseBody.fromString(
        jsonEncode(releaseJson),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (path.endsWith('.apk')) {
      return ResponseBody.fromBytes(
        apkBytes,
        200,
        headers: {
          Headers.contentLengthHeader: ['${apkBytes.length}'],
        },
      );
    }
    if (path.endsWith('SHA256SUMS.txt')) {
      return ResponseBody.fromString(
        checksumsBody ?? '',
        200,
        headers: {
          Headers.contentTypeHeader: ['text/plain'],
        },
      );
    }
    return ResponseBody.fromString('Not found', 404);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('SemanticVersion', () {
    test('parses and compares versions numerically including prereleases', () {
      final v100 = SemanticVersion.tryParse('v1.0.0')!;
      final v120 = SemanticVersion.tryParse('1.2.0+4')!;
      final v1100 = SemanticVersion.tryParse('v1.10.0')!;
      final v120Beta = SemanticVersion.tryParse('v1.2.0-beta.1')!;

      expect(v120 > v100, isTrue);
      expect(v1100 > v120, isTrue);
      expect(v120 > v120Beta, isTrue);
      expect(v100 > v120, isFalse);
    });
  });

  group('selectBestApkAsset & parseSha256ForAsset', () {
    const assets = [
      GitHubReleaseAsset(
        name: 'NextEp-v1.1.0-store-universal.apk',
        downloadUrl: 'https://example.com/store.apk',
        sizeBytes: 30000000,
      ),
      GitHubReleaseAsset(
        name: 'NextEp-v1.1.0-direct-armeabi-v7a.apk',
        downloadUrl: 'https://example.com/direct-v7a.apk',
        sizeBytes: 20000000,
      ),
      GitHubReleaseAsset(
        name: 'NextEp-v1.1.0-direct-arm64-v8a.apk',
        downloadUrl: 'https://example.com/direct-arm64.apk',
        sizeBytes: 22000000,
      ),
      GitHubReleaseAsset(
        name: 'NextEp-v1.1.0-direct-universal.apk',
        downloadUrl: 'https://example.com/direct-universal.apk',
        sizeBytes: 31000000,
      ),
      GitHubReleaseAsset(
        name: 'SHA256SUMS.txt',
        downloadUrl: 'https://example.com/SHA256SUMS.txt',
        sizeBytes: 300,
      ),
    ];

    test('prefers direct matching ABI and avoids store APK', () {
      final arm64 = selectBestApkAsset(assets, ['arm64-v8a', 'armeabi-v7a']);
      expect(arm64?.name, 'NextEp-v1.1.0-direct-arm64-v8a.apk');

      final fallbackUniversal = selectBestApkAsset(assets, ['x86_64']);
      expect(fallbackUniversal?.name, 'NextEp-v1.1.0-direct-universal.apk');
    });

    test('parses sha256sum manifest accurately', () {
      const hashA =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      const hashB =
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      const manifest = '''
$hashA  NextEp-v1.1.0-direct-arm64-v8a.apk
$hashB *dist/NextEp-v1.1.0-direct-universal.apk
''';
      expect(
        parseSha256ForAsset(manifest, 'NextEp-v1.1.0-direct-arm64-v8a.apk'),
        hashA,
      );
      expect(
        parseSha256ForAsset(manifest, 'NextEp-v1.1.0-direct-universal.apk'),
        hashB,
      );
    });
  });

  group('GitHubUpdateService', () {
    test('downloads APK and passes SHA-256 verification, rejecting tampered bytes',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('nextep_upd_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final fakeApkBytes = utf8.encode('FAKE-SIGNED-NEXTEP-APK-PAYLOAD');
      final probeFile = File('${tempDir.path}/probe.apk')
        ..writeAsBytesSync(fakeApkBytes);
      final validSha = await GitHubUpdateService.computeFileSha256(probeFile);
      await probeFile.delete();

      final releaseJson = {
        'tag_name': 'v1.1.0',
        'name': 'NextEp v1.1.0',
        'body': '- Improved backups\n- Faster calendar',
        'html_url': 'https://github.com/freddy777-01/NextEp/releases/tag/v1.1.0',
        'published_at': '2026-12-30T20:00:00Z',
        'assets': [
          {
            'name': 'NextEp-v1.1.0-direct-arm64-v8a.apk',
            'browser_download_url':
                'https://example.com/NextEp-v1.1.0-direct-arm64-v8a.apk',
            'size': fakeApkBytes.length,
          },
          {
            'name': 'SHA256SUMS.txt',
            'browser_download_url': 'https://example.com/SHA256SUMS.txt',
            'size': 100,
          },
        ],
      };

      // Valid checksum succeeds
      final okDio = Dio()
        ..httpClientAdapter = _MockGitHubAdapter(
          releaseJson: releaseJson,
          apkBytes: fakeApkBytes,
          checksumsBody: '$validSha  NextEp-v1.1.0-direct-arm64-v8a.apk\n',
        );
      final okService = GitHubUpdateService(
        dio: okDio,
        cacheDirectoryProvider: () async => tempDir,
      );

      final info = await okService.fetchLatestRelease(
        supportedAbis: const ['arm64-v8a'],
      );
      expect(info, isNotNull);
      expect(info!.tagName, 'v1.1.0');
      expect(info.apkAsset?.name, 'NextEp-v1.1.0-direct-arm64-v8a.apk');

      final file = await okService.downloadAndVerifyApk(info);
      expect(await file.exists(), isTrue);
      expect(await file.readAsBytes(), fakeApkBytes);

      // Tampered checksum throws and deletes file
      final badDio = Dio()
        ..httpClientAdapter = _MockGitHubAdapter(
          releaseJson: releaseJson,
          apkBytes: fakeApkBytes,
          checksumsBody:
              '0000000000000000000000000000000000000000000000000000000000000000  NextEp-v1.1.0-direct-arm64-v8a.apk\n',
        );
      final badService = GitHubUpdateService(
        dio: badDio,
        cacheDirectoryProvider: () async => tempDir,
      );
      await expectLater(
        () => badService.downloadAndVerifyApk(info),
        throwsA(isA<UpdateException>()),
      );
    });

    test('returns null cleanly when no GitHub release exists yet (404)', () async {
      final dio = Dio()
        ..httpClientAdapter = _MockGitHubAdapter(
          releaseJson: null,
          statusCode: 404,
        );
      final service = GitHubUpdateService(dio: dio);
      expect(await service.fetchLatestRelease(), isNull);
    });
  });

  group('ProfileScreen flavor-aware App Updates visibility', () {
    final mockPkg = PackageInfo(
      appName: 'NextEp',
      packageName: 'com.femag.nextep',
      version: '1.0.0',
      buildNumber: '1',
    );

    Future<void> pumpProfileWithCaps(
      WidgetTester tester,
      UpdaterCapabilities caps,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            libraryShowsProvider.overrideWith((ref) => Stream.value(const [])),
            allTrackedEpisodesProvider
                .overrideWith((ref) => Stream.value(const [])),
            backupStatesProvider.overrideWith((ref) => Stream.value(const {})),
            packageInfoProvider.overrideWith((ref) async => mockPkg),
            updaterCapabilitiesProvider.overrideWith((ref) async => caps),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('About & Attributions'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows App Updates tile on direct flavor', (tester) async {
      await pumpProfileWithCaps(
        tester,
        const UpdaterCapabilities(
          supported: true,
          channel: 'direct',
          canRequestPackageInstalls: true,
          supportedAbis: ['arm64-v8a'],
        ),
      );

      expect(find.text('App Updates'), findsOneWidget);
      expect(find.textContaining('NextEp v1.0.0 by FEMAG'), findsOneWidget);
    });

    testWidgets('hides App Updates tile on store flavor', (tester) async {
      await pumpProfileWithCaps(
        tester,
        const UpdaterCapabilities.unsupported(channel: 'store'),
      );

      expect(find.text('App Updates'), findsNothing);
      expect(find.textContaining('NextEp v1.0.0 by FEMAG'), findsOneWidget);
    });
  });
}
