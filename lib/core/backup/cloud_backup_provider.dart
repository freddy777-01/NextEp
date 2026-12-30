import 'dart:io';
import 'dart:typed_data';

import '../database/tables/backup_state_table.dart';
import 'backup_models.dart';

/// Shared contract for all NextEp `.nextep` backup destinations:
/// Local File, Google Drive (`appDataFolder`), and Dropbox (App Folder).
abstract interface class CloudBackupProvider {
  BackupProviderType get type;

  bool get isSignedIn;

  String? get accountLabel;

  Future<bool> signIn();

  Future<void> signOut();

  Future<BackupFileMetadata> uploadBackup(File file);

  Future<({Uint8List bytes, BackupFileMetadata metadata})?>
      downloadLatestBackup();

  Future<BackupFileMetadata?> getLastBackupMetadata();
}
