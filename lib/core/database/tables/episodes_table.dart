import 'package:drift/drift.dart';

import 'shows_table.dart';

/// Local-first table storing episodes belonging to a tracked show.
class Episodes extends Table {
  IntColumn get localId => integer().autoIncrement()();

  IntColumn get showLocalId =>
      integer().references(Shows, #localId, onDelete: KeyAction.cascade)();

  IntColumn get seasonNumber => integer()();

  IntColumn get episodeNumber => integer()();

  TextColumn get title => text().withDefault(const Constant(''))();

  DateTimeColumn get airDate => dateTime().nullable()();

  BoolColumn get watched => boolean().withDefault(const Constant(false))();

  DateTimeColumn get watchedAt => dateTime().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {showLocalId, seasonNumber, episodeNumber},
      ];
}
