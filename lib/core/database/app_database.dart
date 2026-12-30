import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables/backup_state_table.dart';
import 'tables/episodes_table.dart';
import 'tables/shows_table.dart';

part 'app_database.g.dart';

/// Primary local-first SQLite database for NextEp.
@DriftDatabase(tables: [Shows, Episodes, BackupStates])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Schema migrations will be added incrementally as schemaVersion grows.
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'nextep_db');
  }
}
