import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../database/app_database.dart';
import '../database/database_providers.dart';
import '../database/tables/backup_state_table.dart';
import '../preferences/preferences_provider.dart';
import 'backup_engine.dart';
import 'cloud_backup_provider.dart';
import 'providers/dropbox_backup_provider.dart';
import 'providers/google_drive_backup_provider.dart';
import 'providers/local_file_backup_provider.dart';

final backupEngineProvider = Provider<BackupEngine>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return BackupEngine(database: db, preferences: prefs);
});

final localFileBackupProvider = Provider<LocalFileBackupProvider>((ref) {
  return LocalFileBackupProvider();
});

final googleDriveBackupProvider = Provider<GoogleDriveBackupProvider>((ref) {
  final config = ref.watch(appConfigProvider);
  return GoogleDriveBackupProvider(
    serverClientId: config.googleServerClientId,
  );
});

final dropboxBackupProvider = Provider<DropboxBackupProvider>((ref) {
  final config = ref.watch(appConfigProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return DropboxBackupProvider(
    appKey: config.dropboxAppKey,
    preferences: prefs,
  );
});

final backupProviderByTypeProvider =
    Provider.family<CloudBackupProvider, BackupProviderType>((ref, type) {
  return switch (type) {
    BackupProviderType.localFile => ref.watch(localFileBackupProvider),
    BackupProviderType.googleDrive => ref.watch(googleDriveBackupProvider),
    BackupProviderType.dropbox => ref.watch(dropboxBackupProvider),
  };
});

final backupStatesProvider =
    StreamProvider<Map<BackupProviderType, BackupStateEntry>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchBackupStates().map((entries) {
    return {for (final e in entries) e.provider: e};
  });
});
