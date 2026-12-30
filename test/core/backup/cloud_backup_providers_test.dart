import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/backup/backup_models.dart';
import 'package:nextep/core/backup/providers/dropbox_backup_provider.dart';
import 'package:nextep/core/backup/providers/google_drive_backup_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  group('GoogleDriveBackupProvider', () {
    test('creates new appDataFolder file, updates on re-upload, and downloads bytes',
        () async {
      var hasRemoteFile = false;
      final storedBytes = Uint8List.fromList([0x4E, 0x58, 0x45, 0x50, 1, 0, 9]);
      final requests = <String>[];

      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          requests.add('${options.method} ${options.uri.path}');

          // List files in appDataFolder
          if (options.method == 'GET' &&
              options.uri.path == '/drive/v3/files') {
            expect(options.queryParameters['spaces'], 'appDataFolder');
            return ResponseBody.fromString(
              jsonEncode({
                'files': hasRemoteFile
                    ? [
                        {
                          'id': 'drive_file_1',
                          'name': kNextEpBackupFileName,
                          'modifiedTime': '2026-12-30T22:00:00Z',
                          'size': '${storedBytes.length}',
                        },
                      ]
                    : [],
              }),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }

          // Multipart create
          if (options.method == 'POST' &&
              options.uri.path == '/upload/drive/v3/files') {
            hasRemoteFile = true;
            return ResponseBody.fromString(
              jsonEncode({
                'id': 'drive_file_1',
                'name': kNextEpBackupFileName,
                'modifiedTime': '2026-12-30T22:00:00Z',
              }),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }

          // Media PATCH update
          if (options.method == 'PATCH' &&
              options.uri.path == '/upload/drive/v3/files/drive_file_1') {
            return ResponseBody.fromString(
              jsonEncode({
                'id': 'drive_file_1',
                'name': kNextEpBackupFileName,
                'modifiedTime': '2026-12-30T22:10:00Z',
              }),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }

          // Download media
          if (options.method == 'GET' &&
              options.uri.path == '/drive/v3/files/drive_file_1') {
            return ResponseBody.fromBytes(storedBytes, 200);
          }

          return ResponseBody.fromString('Not found', 404);
        });

      final provider = GoogleDriveBackupProvider(
        dio: dio,
        authHeadersResolver: () async => {'Authorization': 'Bearer test_token'},
        accountEmailOverride: 'user@example.com',
      );

      final tempDir = await Directory.systemTemp.createTemp('nextep_drive_test');
      addTearDown(() => tempDir.delete(recursive: true));
      final tempFile = File('${tempDir.path}/$kNextEpBackupFileName');
      await tempFile.writeAsBytes(storedBytes);

      // 1st upload -> POST multipart create
      final first = await provider.uploadBackup(tempFile);
      expect(first.remoteFileId, 'drive_file_1');

      // 2nd upload -> PATCH media update
      final second = await provider.uploadBackup(tempFile);
      expect(second.remoteFileId, 'drive_file_1');

      // Download -> returns exact bytes
      final downloaded = await provider.downloadLatestBackup();
      expect(downloaded, isNotNull);
      expect(downloaded!.bytes, storedBytes);
      expect(
        requests,
        containsAll([
          'POST /upload/drive/v3/files',
          'PATCH /upload/drive/v3/files/drive_file_1',
          'GET /drive/v3/files/drive_file_1',
        ]),
      );
    });
  });

  group('DropboxBackupProvider', () {
    test('completes PKCE sign-in, uploads, inspects metadata, and downloads',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final payloadBytes =
          Uint8List.fromList([0x4E, 0x58, 0x45, 0x50, 1, 0, 42]);

      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          if (options.uri.path == '/oauth2/token') {
            return ResponseBody.fromString(
              jsonEncode({
                'access_token': 'dbx_access_123',
                'refresh_token': 'dbx_refresh_456',
                'expires_in': 14400,
              }),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }

          if (options.uri.path == '/2/users/get_current_account') {
            return ResponseBody.fromString(
              jsonEncode({'email': 'freddy@femag.dev'}),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }

          if (options.uri.path == '/2/files/upload') {
            return ResponseBody.fromString(
              jsonEncode({
                'id': 'id:dbx_backup_1',
                'name': kNextEpBackupFileName,
                'server_modified': '2026-12-30T22:20:00Z',
                'size': payloadBytes.length,
              }),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }

          if (options.uri.path == '/2/files/get_metadata') {
            return ResponseBody.fromString(
              jsonEncode({
                'id': 'id:dbx_backup_1',
                'name': kNextEpBackupFileName,
                'server_modified': '2026-12-30T22:20:00Z',
                'size': payloadBytes.length,
              }),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }

          if (options.uri.path == '/2/files/download') {
            return ResponseBody.fromBytes(
              payloadBytes,
              200,
              headers: {
                'dropbox-api-result': [
                  jsonEncode({
                    'id': 'id:dbx_backup_1',
                    'name': kNextEpBackupFileName,
                    'server_modified': '2026-12-30T22:20:00Z',
                    'size': payloadBytes.length,
                  }),
                ],
              },
            );
          }

          return ResponseBody.fromString('Not found', 404);
        });

      final provider = DropboxBackupProvider(
        appKey: 'dropbox_app_key_test',
        preferences: prefs,
        dio: dio,
        webAuthenticator: (url, scheme) async {
          expect(scheme, 'nextep');
          expect(url, contains('code_challenge_method=S256'));
          return 'nextep://auth/dropbox?code=pkce_auth_code_xyz';
        },
      );

      final signedIn = await provider.signIn();
      expect(signedIn, isTrue);
      expect(provider.isSignedIn, isTrue);
      expect(provider.accountLabel, 'freddy@femag.dev');

      final tempDir = await Directory.systemTemp.createTemp('nextep_dbx_test');
      addTearDown(() => tempDir.delete(recursive: true));
      final tempFile = File('${tempDir.path}/$kNextEpBackupFileName');
      await tempFile.writeAsBytes(payloadBytes);

      final uploaded = await provider.uploadBackup(tempFile);
      expect(uploaded.remoteFileId, 'id:dbx_backup_1');

      final meta = await provider.getLastBackupMetadata();
      expect(meta?.fileName, kNextEpBackupFileName);

      final downloaded = await provider.downloadLatestBackup();
      expect(downloaded, isNotNull);
      expect(downloaded!.bytes, payloadBytes);
    });
  });
}
