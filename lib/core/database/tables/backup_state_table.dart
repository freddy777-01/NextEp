import 'package:drift/drift.dart';

/// Supported backup providers sharing the `nextep_backup.nextep` contract.
enum BackupProviderType {
  localFile('local_file', 'Local .nextep'),
  googleDrive('google_drive', 'Google Drive'),
  dropbox('dropbox', 'Dropbox');

  const BackupProviderType(this.storageKey, this.label);

  final String storageKey;
  final String label;

  static BackupProviderType fromStorageKey(String key) {
    return BackupProviderType.values.firstWhere(
      (value) => value.storageKey == key,
      orElse: () => BackupProviderType.localFile,
    );
  }
}

class BackupProviderTypeConverter
    extends TypeConverter<BackupProviderType, String> {
  const BackupProviderTypeConverter();

  @override
  BackupProviderType fromSql(String fromDb) =>
      BackupProviderType.fromStorageKey(fromDb);

  @override
  String toSql(BackupProviderType value) => value.storageKey;
}

/// Tracks backup and restore metadata per backup provider.
@DataClassName('BackupStateEntry')
class BackupStates extends Table {
  @override
  String get tableName => 'backup_state';

  TextColumn get provider => text().map(const BackupProviderTypeConverter())();

  DateTimeColumn get lastBackupAt => dateTime().nullable()();

  DateTimeColumn get lastRestoreAt => dateTime().nullable()();

  TextColumn get remoteFileId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {provider};
}
