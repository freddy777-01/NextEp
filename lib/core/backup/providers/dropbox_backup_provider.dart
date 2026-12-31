import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/tables/backup_state_table.dart';
import '../backup_models.dart';
import '../cloud_backup_provider.dart';

typedef DropboxWebAuthenticator = Future<String> Function(
  String authUrl,
  String callbackScheme,
);

/// Cloud backup provider storing `/nextep_backup.nextep` inside Dropbox's
/// App Folder (`/Apps/NextEp/`) using zero-secret PKCE OAuth 2.0.
class DropboxBackupProvider implements CloudBackupProvider {
  DropboxBackupProvider({
    required String appKey,
    required SharedPreferences preferences,
    Dio? dio,
    DropboxWebAuthenticator? webAuthenticator,
  })  : _appKey = appKey.trim(),
        _prefs = preferences,
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 25),
              ),
            ),
        _webAuthenticator = webAuthenticator ??
            ((url, scheme) => FlutterWebAuth2.authenticate(
                  url: url,
                  callbackUrlScheme: scheme,
                ));

  static const String callbackScheme = 'nextep';
  static const String redirectUri = '$callbackScheme://auth/dropbox';
  static const String remotePath = '/$kNextEpBackupFileName';

  static const String _accessTokenKey = 'nextep_dropbox_access_token';
  static const String _refreshTokenKey = 'nextep_dropbox_refresh_token';
  static const String _expiresAtKey = 'nextep_dropbox_expires_at';
  static const String _accountLabelKey = 'nextep_dropbox_account_label';

  final String _appKey;
  final SharedPreferences _prefs;
  final Dio _dio;
  final DropboxWebAuthenticator _webAuthenticator;

  bool get isConfigured => _appKey.isNotEmpty;

  @override
  BackupProviderType get type => BackupProviderType.dropbox;

  @override
  bool get isSignedIn =>
      (_prefs.getString(_accessTokenKey)?.isNotEmpty ?? false) ||
      (_prefs.getString(_refreshTokenKey)?.isNotEmpty ?? false);

  @override
  String? get accountLabel => _prefs.getString(_accountLabelKey);

  @override
  Future<bool> signIn() async {
    if (!isConfigured) {
      throw const BackupException(
        kDebugMode
            ? 'Dropbox App Key is not configured yet. Add DROPBOX_APP_KEY in config/env.dev.json and restart the app.'
            : 'Dropbox backup is temporarily unavailable in this build. You can still use Device Backup or Google Drive.',
        isAuthRequired: true,
      );
    }

    final verifier = _generateCodeVerifier();
    final challenge = await _computeCodeChallenge(verifier);

    final authUri = Uri.https('www.dropbox.com', '/oauth2/authorize', {
      'client_id': _appKey,
      'response_type': 'code',
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      'token_access_type': 'offline',
      'redirect_uri': redirectUri,
    });

    final String callbackUrl;
    try {
      callbackUrl = await _webAuthenticator(authUri.toString(), callbackScheme);
    } catch (_) {
      return false;
    }

    final parsed = Uri.tryParse(callbackUrl);
    final code = parsed?.queryParameters['code'];
    if (code == null || code.isEmpty) {
      final err = parsed?.queryParameters['error_description'] ??
          parsed?.queryParameters['error'];
      if (err != null) {
        throw BackupException('Dropbox sign-in declined: $err');
      }
      return false;
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        'https://api.dropboxapi.com/oauth2/token',
        data: {
          'code': code,
          'grant_type': 'authorization_code',
          'client_id': _appKey,
          'code_verifier': verifier,
          'redirect_uri': redirectUri,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      await _persistTokenResponse(response.data ?? const {});
      await _fetchAndSaveAccountLabel();
      return true;
    } on DioException catch (e) {
      throw BackupException(
        'Dropbox token exchange failed: ${e.message ?? e.response?.statusCode}',
      );
    }
  }

  @override
  Future<void> signOut() async {
    await _prefs.remove(_accessTokenKey);
    await _prefs.remove(_refreshTokenKey);
    await _prefs.remove(_expiresAtKey);
    await _prefs.remove(_accountLabelKey);
  }

  Future<String> _getValidAccessToken() async {
    final accessToken = _prefs.getString(_accessTokenKey);
    final expiresAt = DateTime.tryParse(_prefs.getString(_expiresAtKey) ?? '');
    if (accessToken != null &&
        accessToken.isNotEmpty &&
        (expiresAt == null ||
            expiresAt.isAfter(DateTime.now().toUtc().add(const Duration(minutes: 2))))) {
      return accessToken;
    }

    final refreshToken = _prefs.getString(_refreshTokenKey);
    if (refreshToken == null || refreshToken.isEmpty || !isConfigured) {
      throw const BackupException(
        'Sign in to Dropbox first.',
        isAuthRequired: true,
      );
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        'https://api.dropboxapi.com/oauth2/token',
        data: {
          'grant_type': 'refresh_token',
          'refresh_token': refreshToken,
          'client_id': _appKey,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      await _persistTokenResponse(response.data ?? const {});
      final refreshed = _prefs.getString(_accessTokenKey);
      if (refreshed == null || refreshed.isEmpty) {
        throw const BackupException(
          'Dropbox session expired. Please sign in again.',
          isAuthRequired: true,
        );
      }
      return refreshed;
    } on DioException catch (e) {
      throw BackupException(
        'Dropbox session refresh failed: ${e.message ?? e.response?.statusCode}',
        isAuthRequired: true,
      );
    }
  }

  Future<void> _persistTokenResponse(Map<String, dynamic> data) async {
    final access = data['access_token'] as String?;
    final refresh = data['refresh_token'] as String?;
    final expiresIn = (data['expires_in'] as num?)?.toInt();

    if (access != null && access.isNotEmpty) {
      await _prefs.setString(_accessTokenKey, access);
    }
    if (refresh != null && refresh.isNotEmpty) {
      await _prefs.setString(_refreshTokenKey, refresh);
    }
    if (expiresIn != null && expiresIn > 0) {
      final expiresAt = DateTime.now().toUtc().add(Duration(seconds: expiresIn));
      await _prefs.setString(_expiresAtKey, expiresAt.toIso8601String());
    }
  }

  Future<void> _fetchAndSaveAccountLabel() async {
    try {
      final token = await _getValidAccessToken();
      final res = await _dio.post<Map<String, dynamic>>(
        'https://api.dropboxapi.com/2/users/get_current_account',
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
      final email = res.data?['email'] as String?;
      if (email != null && email.isNotEmpty) {
        await _prefs.setString(_accountLabelKey, email);
      }
    } catch (_) {
      // Non-fatal: label simply stays generic if account profile fails.
    }
  }

  @override
  Future<BackupFileMetadata?> getLastBackupMetadata() async {
    final token = await _getValidAccessToken();
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        'https://api.dropboxapi.com/2/files/get_metadata',
        data: {'path': remotePath},
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      final data = response.data;
      if (data == null) return null;
      return BackupFileMetadata(
        provider: BackupProviderType.dropbox,
        fileName: data['name'] as String? ?? kNextEpBackupFileName,
        remoteFileId: data['id'] as String?,
        modifiedAt:
            DateTime.tryParse(data['server_modified'] as String? ?? ''),
        sizeBytes: (data['size'] as num?)?.toInt(),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        // Dropbox returns 409 path/not_found when no backup exists yet.
        return null;
      }
      throw BackupException(
        'Could not check Dropbox backup: ${e.message ?? e.response?.statusCode}',
      );
    }
  }

  @override
  Future<BackupFileMetadata> uploadBackup(File file) async {
    final token = await _getValidAccessToken();
    final bytes = await file.readAsBytes();
    final apiArg = jsonEncode({
      'path': remotePath,
      'mode': 'overwrite',
      'autorename': false,
      'mute': true,
    });

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        'https://content.dropboxapi.com/2/files/upload',
        data: Stream<List<int>>.value(bytes),
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Dropbox-API-Arg': apiArg,
            'Content-Type': 'application/octet-stream',
            'Content-Length': bytes.length,
          },
        ),
      );
      final data = response.data ?? const <String, dynamic>{};
      return BackupFileMetadata(
        provider: BackupProviderType.dropbox,
        fileName: data['name'] as String? ?? kNextEpBackupFileName,
        remoteFileId: data['id'] as String?,
        modifiedAt:
            DateTime.tryParse(data['server_modified'] as String? ?? '') ??
                DateTime.now().toUtc(),
        sizeBytes: bytes.length,
      );
    } on DioException catch (e) {
      throw BackupException(
        'Dropbox upload failed: ${e.message ?? e.response?.statusCode}',
      );
    }
  }

  @override
  Future<({Uint8List bytes, BackupFileMetadata metadata})?>
      downloadLatestBackup() async {
    final token = await _getValidAccessToken();
    final apiArg = jsonEncode({'path': remotePath});

    try {
      final response = await _dio.post<List<int>>(
        'https://content.dropboxapi.com/2/files/download',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Dropbox-API-Arg': apiArg,
          },
          responseType: ResponseType.bytes,
        ),
      );
      final raw = response.data;
      if (raw == null || raw.isEmpty) return null;

      BackupFileMetadata metadata = BackupFileMetadata(
        provider: BackupProviderType.dropbox,
        fileName: kNextEpBackupFileName,
        sizeBytes: raw.length,
      );
      final rawHeader = response.headers.value('dropbox-api-result');
      if (rawHeader != null && rawHeader.isNotEmpty) {
        try {
          final parsed = Map<String, dynamic>.from(jsonDecode(rawHeader) as Map);
          metadata = BackupFileMetadata(
            provider: BackupProviderType.dropbox,
            fileName: parsed['name'] as String? ?? kNextEpBackupFileName,
            remoteFileId: parsed['id'] as String?,
            modifiedAt:
                DateTime.tryParse(parsed['server_modified'] as String? ?? ''),
            sizeBytes: (parsed['size'] as num?)?.toInt() ?? raw.length,
          );
        } catch (_) {}
      }

      return (bytes: Uint8List.fromList(raw), metadata: metadata);
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        return null;
      }
      throw BackupException(
        'Dropbox download failed: ${e.message ?? e.response?.statusCode}',
      );
    }
  }

  static String _generateCodeVerifier() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final rng = Random.secure();
    return List.generate(64, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  static Future<String> _computeCodeChallenge(String verifier) async {
    final hash = await Sha256().hash(utf8.encode(verifier));
    return base64UrlEncode(hash.bytes).replaceAll('=', '');
  }
}
