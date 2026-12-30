import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../database/tables/backup_state_table.dart';
import '../backup_models.dart';
import '../cloud_backup_provider.dart';

/// Offline `.nextep` export/import provider powered by the native system file picker
/// (zero storage permissions required via Android SAF / iOS document picker).
class LocalFileBackupProvider implements CloudBackupProvider {
  LocalFileBackupProvider();

  BackupFileMetadata? _lastMetadata;

  @override
  BackupProviderType get type => BackupProviderType.localFile;

  @override
  bool get isSignedIn => true;

  @override
  String? get accountLabel => 'On this device';

  @override
  Future<bool> signIn() async => true;

  @override
  Future<void> signOut() async {}

  @override
  Future<BackupFileMetadata> uploadBackup(File file) async {
    final bytes = await file.readAsBytes();
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Save NextEp Backup (.nextep)',
      fileName: kNextEpBackupFileName,
      bytes: bytes,
      mimeType: 'application/octet-stream',
    );
    if (savedUri == null) {
      throw const BackupException('Export cancelled.', isCancelled: true);
    }

    final metadata = BackupFileMetadata(
      provider: BackupProviderType.localFile,
      fileName: kNextEpBackupFileName,
      remoteFileId: savedUri.toString(),
      modifiedAt: DateTime.now().toUtc(),
      sizeBytes: bytes.length,
    );
    _lastMetadata = metadata;
    return metadata;
  }

  @override
  Future<({Uint8List bytes, BackupFileMetadata metadata})?>
      downloadLatestBackup() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Select NextEp Backup (.nextep)',
      type: FileType.any,
    );
    if (files.isEmpty) {
      throw const BackupException('Import cancelled.', isCancelled: true);
    }

    final picked = files.first;
    final bytes = await picked.xFile.readAsBytes();
    if (bytes.isEmpty) {
      throw const BackupException('Selected backup file is empty.');
    }

    final metadata = BackupFileMetadata(
      provider: BackupProviderType.localFile,
      fileName: picked.name,
      remoteFileId: picked.uri.toString(),
      modifiedAt: DateTime.now().toUtc(),
      sizeBytes: bytes.length,
    );
    _lastMetadata = metadata;
    return (bytes: bytes, metadata: metadata);
  }

  @override
  Future<BackupFileMetadata?> getLastBackupMetadata() async => _lastMetadata;
}
