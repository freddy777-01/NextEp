import 'package:drift/drift.dart';

/// Metadata provider source for a tracked TV show or movie.
enum MediaSource {
  tmdb('tmdb'),
  tvdb('tvdb');

  const MediaSource(this.storageKey);

  final String storageKey;

  static MediaSource fromStorageKey(String key) {
    return MediaSource.values.firstWhere(
      (value) => value.storageKey == key,
      orElse: () => MediaSource.tmdb,
    );
  }
}

class MediaSourceConverter extends TypeConverter<MediaSource, String> {
  const MediaSourceConverter();

  @override
  MediaSource fromSql(String fromDb) => MediaSource.fromStorageKey(fromDb);

  @override
  String toSql(MediaSource value) => value.storageKey;
}

/// Media category normalized into the local `shows` table.
enum MediaType {
  tv('tv'),
  movie('movie');

  const MediaType(this.storageKey);

  final String storageKey;

  static MediaType fromStorageKey(String key) {
    return MediaType.values.firstWhere(
      (value) => value.storageKey == key,
      orElse: () => MediaType.tv,
    );
  }
}

class MediaTypeConverter extends TypeConverter<MediaType, String> {
  const MediaTypeConverter();

  @override
  MediaType fromSql(String fromDb) => MediaType.fromStorageKey(fromDb);

  @override
  String toSql(MediaType value) => value.storageKey;
}

/// User watch status for a show or movie.
enum ShowStatus {
  watching('watching', 'Watching'),
  completed('completed', 'Completed'),
  onHold('on_hold', 'On Hold'),
  dropped('dropped', 'Dropped');

  const ShowStatus(this.storageKey, this.label);

  final String storageKey;
  final String label;

  static ShowStatus fromStorageKey(String key) {
    return ShowStatus.values.firstWhere(
      (value) => value.storageKey == key,
      orElse: () => ShowStatus.watching,
    );
  }
}

class ShowStatusConverter extends TypeConverter<ShowStatus, String> {
  const ShowStatusConverter();

  @override
  ShowStatus fromSql(String fromDb) => ShowStatus.fromStorageKey(fromDb);

  @override
  String toSql(ShowStatus value) => value.storageKey;
}

/// Local-first table storing tracked TV shows and movies.
class Shows extends Table {
  IntColumn get localId => integer().autoIncrement()();

  TextColumn get source => text().map(const MediaSourceConverter())();

  TextColumn get externalId => text()();

  TextColumn get mediaType => text()
      .map(const MediaTypeConverter())
      .withDefault(const Constant('tv'))();

  TextColumn get title => text()();

  TextColumn get overview => text().withDefault(const Constant(''))();

  TextColumn get posterPath => text().nullable()();

  TextColumn get status => text()
      .map(const ShowStatusConverter())
      .withDefault(const Constant('watching'))();

  DateTimeColumn get lastSyncedAt => dateTime().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {source, externalId},
      ];
}
