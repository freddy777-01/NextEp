import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../database/tables/backup_state_table.dart';
import '../backup_models.dart';
import '../cloud_backup_provider.dart';

typedef AuthHeadersResolver = Future<Map<String, String>> Function();

/// Cloud backup provider storing `nextep_backup.nextep` inside the user's hidden
/// Google Drive `appDataFolder` (zero access to any other Drive files).
class GoogleDriveBackupProvider implements CloudBackupProvider {
  GoogleDriveBackupProvider({
    Dio? dio,
    this._serverClientId = '',
    this._authHeadersResolver,
    this._accountEmailOverride,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 25),
              ),
            );

  static const String driveAppDataScope =
      'https://www.googleapis.com/auth/drive.appdata';
  static const String _filesApiUrl =
      'https://www.googleapis.com/drive/v3/files';
  static const String _uploadApiUrl =
      'https://www.googleapis.com/upload/drive/v3/files';

  final Dio _dio;
  final String _serverClientId;
  final AuthHeadersResolver? _authHeadersResolver;
  final String? _accountEmailOverride;

  bool _initialized = false;
  GoogleSignInAccount? _account;

  @override
  BackupProviderType get type => BackupProviderType.googleDrive;

  @override
  bool get isSignedIn =>
      _authHeadersResolver != null || _account != null;

  @override
  String? get accountLabel => _accountEmailOverride ?? _account?.email;

  Future<void> _ensureInitialized() async {
    if (_initialized || _authHeadersResolver != null) return;
    if (_serverClientId.isEmpty) {
      throw const BackupException(
        kDebugMode
            ? 'Google Drive is not configured yet. Add GOOGLE_SERVER_CLIENT_ID in config/env.dev.json and restart the app.'
            : 'Google Drive backup is temporarily unavailable in this build. You can still use Device Backup or Dropbox.',
      );
    }
    await GoogleSignIn.instance.initialize(
      serverClientId: _serverClientId,
    );
    _initialized = true;
  }

  @override
  Future<bool> signIn() async {
    if (_authHeadersResolver != null) return true;
    await _ensureInitialized();
    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const [driveAppDataScope],
      );
      await account.authorizationClient.authorizeScopes(
        const [driveAppDataScope],
      );
      _account = account;
      return true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return false;
      }
      throw BackupException(
        'Google Sign-In failed: ${e.description ?? e.code.name}',
        isAuthRequired: true,
      );
    } catch (e) {
      throw BackupException('Google Sign-In failed: $e', isAuthRequired: true);
    }
  }

  @override
  Future<void> signOut() async {
    _account = null;
    if (_authHeadersResolver != null) return;
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  Future<Map<String, String>> _getAuthHeaders() async {
    if (_authHeadersResolver != null) {
      return _authHeadersResolver();
    }
    final account = _account;
    if (account == null) {
      throw const BackupException(
        'Sign in to Google Drive first.',
        isAuthRequired: true,
      );
    }
    final headers = await account.authorizationClient.authorizationHeaders(
      const [driveAppDataScope],
      promptIfNecessary: true,
    );
    if (headers == null || headers.isEmpty) {
      throw const BackupException(
        'Google Drive backup permission was not granted.',
        isAuthRequired: true,
      );
    }
    return headers;
  }

  @override
  Future<BackupFileMetadata?> getLastBackupMetadata() async {
    final headers = await _getAuthHeaders();
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        _filesApiUrl,
        queryParameters: {
          'spaces': 'appDataFolder',
          'q': "name = '$kNextEpBackupFileName' and trashed = false",
          'fields': 'files(id,name,modifiedTime,size)',
          'orderBy': 'modifiedTime desc',
          'pageSize': 1,
        },
        options: Options(headers: headers),
      );
      final files = (response.data?['files'] as List<dynamic>? ?? const []);
      if (files.isEmpty || files.first is! Map) return null;
      final file = Map<String, dynamic>.from(files.first as Map);
      return BackupFileMetadata(
        provider: BackupProviderType.googleDrive,
        fileName: file['name'] as String? ?? kNextEpBackupFileName,
        remoteFileId: file['id'] as String?,
        modifiedAt: DateTime.tryParse(file['modifiedTime'] as String? ?? ''),
        sizeBytes: int.tryParse(file['size']?.toString() ?? ''),
      );
    } on DioException catch (e) {
      throw BackupException(
        'Could not check Google Drive backup: ${e.message ?? e.response?.statusCode}',
      );
    }
  }

  @override
  Future<BackupFileMetadata> uploadBackup(File file) async {
    final headers = await _getAuthHeaders();
    final bytes = await file.readAsBytes();
    final existing = await getLastBackupMetadata();

    try {
      if (existing?.remoteFileId != null) {
        final response = await _dio.patch<Map<String, dynamic>>(
          '$_uploadApiUrl/${existing!.remoteFileId}',
          queryParameters: {
            'uploadType': 'media',
            'fields': 'id,name,modifiedTime,size',
          },
          data: Stream<List<int>>.value(bytes),
          options: Options(
            headers: {
              ...headers,
              'Content-Type': 'application/octet-stream',
              'Content-Length': bytes.length,
            },
          ),
        );
        final data = response.data ?? const <String, dynamic>{};
        return BackupFileMetadata(
          provider: BackupProviderType.googleDrive,
          fileName: data['name'] as String? ?? kNextEpBackupFileName,
          remoteFileId: data['id'] as String? ?? existing.remoteFileId,
          modifiedAt:
              DateTime.tryParse(data['modifiedTime'] as String? ?? '') ??
                  DateTime.now().toUtc(),
          sizeBytes: bytes.length,
        );
      }

      // Multipart create in `appDataFolder`.
      const boundary = 'nextep_drive_boundary_v1';
      final metadataJson = jsonEncode({
        'name': kNextEpBackupFileName,
        'parents': ['appDataFolder'],
      });
      final body = BytesBuilder(copy: false)
        ..add(utf8.encode('--$boundary\r\n'))
        ..add(utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'))
        ..add(utf8.encode('$metadataJson\r\n'))
        ..add(utf8.encode('--$boundary\r\n'))
        ..add(utf8.encode('Content-Type: application/octet-stream\r\n\r\n'))
        ..add(bytes)
        ..add(utf8.encode('\r\n--$boundary--'));
      final payload = body.takeBytes();

      final response = await _dio.post<Map<String, dynamic>>(
        _uploadApiUrl,
        queryParameters: {
          'uploadType': 'multipart',
          'fields': 'id,name,modifiedTime,size',
        },
        data: Stream<List<int>>.value(payload),
        options: Options(
          headers: {
            ...headers,
            'Content-Type': 'multipart/related; boundary=$boundary',
            'Content-Length': payload.length,
          },
        ),
      );

      final data = response.data ?? const <String, dynamic>{};
      return BackupFileMetadata(
        provider: BackupProviderType.googleDrive,
        fileName: data['name'] as String? ?? kNextEpBackupFileName,
        remoteFileId: data['id'] as String?,
        modifiedAt:
            DateTime.tryParse(data['modifiedTime'] as String? ?? '') ??
                DateTime.now().toUtc(),
        sizeBytes: bytes.length,
      );
    } on DioException catch (e) {
      throw BackupException(
        'Google Drive upload failed: ${e.message ?? e.response?.statusCode}',
      );
    }
  }

  @override
  Future<({Uint8List bytes, BackupFileMetadata metadata})?>
      downloadLatestBackup() async {
    final existing = await getLastBackupMetadata();
    if (existing?.remoteFileId == null) return null;

    final headers = await _getAuthHeaders();
    try {
      final response = await _dio.get<List<int>>(
        '$_filesApiUrl/${existing!.remoteFileId}',
        queryParameters: {'alt': 'media'},
        options: Options(
          headers: headers,
          responseType: ResponseType.bytes,
        ),
      );
      final raw = response.data;
      if (raw == null || raw.isEmpty) return null;
      return (bytes: Uint8List.fromList(raw), metadata: existing);
    } on DioException catch (e) {
      throw BackupException(
        'Google Drive download failed: ${e.message ?? e.response?.statusCode}',
      );
    }
  }
}
