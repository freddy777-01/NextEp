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
  tv('tv', 'TV Show'),
  movie('movie', 'Movie');

  const MediaType(this.storageKey, this.label);

  final String storageKey;
  final String label;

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
  wishlist('wishlist', 'Wishlist'),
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
      orElse: () => ShowStatus.wishlist,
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

  TextColumn get backdropPath => text().nullable()();

  DateTimeColumn get releaseDate => dateTime().nullable()();

  RealColumn get voteAverage => real().nullable()();

  IntColumn get voteCount => integer().withDefault(const Constant(0))();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();

  /// Comma-separated TMDB genre IDs for local-first taste learning.
  TextColumn get genreIds => text().withDefault(const Constant(''))();

  /// Remote release/production status from TMDB (e.g. `Returning Series`,
  /// `In Production`, `Planned`, `Ended`, `Canceled`, `Released`).
  TextColumn get productionStatus => text().nullable()();

  TextColumn get status => text()
      .map(const ShowStatusConverter())
      .withDefault(const Constant('watching'))();

  DateTimeColumn get lastSyncedAt => dateTime().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {source, externalId},
      ];
}

/// Returns true when TMDB reports a TV series as continuing or upcoming
/// (more seasons or episodes expected even if no air date is announced yet).
bool isContinuingProductionStatus(String? status) {
  final normalized = status?.trim().toLowerCase() ?? '';
  return normalized == 'returning series' ||
      normalized == 'in production' ||
      normalized == 'planned' ||
      normalized == 'pilot';
}

/// Returns true when TMDB reports a TV series as permanently finished.
bool isEndedProductionStatus(String? status) {
  final normalized = status?.trim().toLowerCase() ?? '';
  return normalized == 'ended' ||
      normalized == 'canceled' ||
      normalized == 'cancelled';
}
