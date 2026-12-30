import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_flavor.dart';

/// Compile-time application configuration injected via `--dart-define`
/// or `--dart-define-from-file=config/env.dev.json`.
///
/// Never commit real API keys into source control; copy `config/env.example.json`
/// to a gitignored file such as `config/env.dev.json`.
class AppConfig {
  const AppConfig({
    required this.flavor,
    required this.tmdbApiKey,
    required this.tmdbReadAccessToken,
    required this.tvdbApiKey,
    required this.dropboxAppKey,
    this.googleServerClientId = '',
  });

  factory AppConfig.fromEnvironment() {
    const rawFlavor = String.fromEnvironment(
      'APP_FLAVOR',
      defaultValue: 'dev',
    );
    return AppConfig(
      flavor: AppFlavor.fromEnvironment(rawFlavor),
      tmdbApiKey: const String.fromEnvironment('TMDB_API_KEY'),
      tmdbReadAccessToken: const String.fromEnvironment(
        'TMDB_READ_ACCESS_TOKEN',
      ),
      tvdbApiKey: const String.fromEnvironment('TVDB_API_KEY'),
      dropboxAppKey: const String.fromEnvironment('DROPBOX_APP_KEY'),
      googleServerClientId: const String.fromEnvironment(
        'GOOGLE_SERVER_CLIENT_ID',
      ),
    );
  }

  final AppFlavor flavor;
  final String tmdbApiKey;
  final String tmdbReadAccessToken;
  final String tvdbApiKey;
  final String dropboxAppKey;
  final String googleServerClientId;

  bool get isDev => flavor == AppFlavor.dev;
  bool get isProd => flavor == AppFlavor.prod;

  bool get hasTmdbCredentials =>
      tmdbReadAccessToken.isNotEmpty || tmdbApiKey.isNotEmpty;

  bool get hasTvdbCredentials => tvdbApiKey.isNotEmpty;

  bool get hasDropboxCredentials => dropboxAppKey.isNotEmpty;

  bool get hasGoogleDriveCredentials => googleServerClientId.isNotEmpty;
}

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});
