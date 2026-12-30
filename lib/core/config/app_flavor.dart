/// Build flavor for the NextEp application, supplied via `--dart-define=APP_FLAVOR=...`.
enum AppFlavor {
  dev,
  prod;

  static AppFlavor fromEnvironment(String value) {
    return switch (value.trim().toLowerCase()) {
      'prod' || 'production' => AppFlavor.prod,
      _ => AppFlavor.dev,
    };
  }

  String get displayName => switch (this) {
        AppFlavor.dev => 'Development',
        AppFlavor.prod => 'Production',
      };
}
