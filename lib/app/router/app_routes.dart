import '../../core/database/tables/shows_table.dart';
import '../../core/metadata/models/media_models.dart';

/// Named route paths for NextEp's navigation graph.
abstract final class AppRoutes {
  static const String shows = '/shows';
  static const String movies = '/movies';
  static const String explore = '/explore';
  static const String calendar = '/calendar';
  static const String profile = '/profile';
  static const String library = '/profile/library';
  static const String about = '/profile/about';
  static const String catalogFeed = '/explore/feed/:feedKey';
  static const String personalizedFeed = '/explore/for-you/:mediaType';
  static const String mediaDetail = '/explore/detail/:mediaType/:externalId';

  static String catalogFeedPath(
    CatalogFeedType feed, {
    UpcomingWindow? upcomingWindow,
  }) {
    final base = '/explore/feed/${feed.cacheKey}';
    if (upcomingWindow != null && upcomingWindow != UpcomingWindow.all) {
      return '$base?window=${upcomingWindow.storageKey}';
    }
    return base;
  }

  static String personalizedFeedPath(MediaType mediaType) {
    return '/explore/for-you/${mediaType.storageKey}';
  }

  static String mediaDetailPath({
    required MediaType mediaType,
    required String externalId,
  }) {
    return '/explore/detail/${mediaType.storageKey}/$externalId';
  }
}
