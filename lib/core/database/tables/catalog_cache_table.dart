import 'package:drift/drift.dart';

/// Persistent local TTL cache for discovery feeds and metadata API responses.
@DataClassName('CatalogCacheEntry')
class CatalogCacheEntries extends Table {
  @override
  String get tableName => 'catalog_cache';

  TextColumn get cacheKey => text()();

  TextColumn get payloadJson => text()();

  DateTimeColumn get cachedAt => dateTime()();

  DateTimeColumn get expiresAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {cacheKey};
}
