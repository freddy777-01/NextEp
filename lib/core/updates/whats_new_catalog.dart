/// A single highlighted change shown inside the playful "What's New" modal.
class WhatsNewItem {
  const WhatsNewItem({
    required this.emoji,
    required this.title,
    required this.description,
  });

  final String emoji;
  final String title;
  final String description;
}

/// Curated, user-friendly release highlights for a NextEp app version.
class WhatsNewRelease {
  const WhatsNewRelease({
    required this.version,
    required this.heroEmoji,
    required this.headline,
    required this.subtitle,
    required this.items,
  });

  /// Semantic version without build number (e.g. `1.1.1`).
  final String version;
  final String heroEmoji;
  final String headline;
  final String subtitle;
  final List<WhatsNewItem> items;
}

/// Ordered newest-first catalog of NextEp release highlights.
///
/// Whenever cutting a new release, add a new [WhatsNewRelease] at the top of
/// this list so upgrading users automatically see it once on first launch.
const List<WhatsNewRelease> kWhatsNewCatalog = [
  WhatsNewRelease(
    version: '1.1.1',
    heroEmoji: '🎉',
    headline: 'Fresh Polish & Badges!',
    subtitle: 'Your library now shines everywhere you browse.',
    items: [
      WhatsNewItem(
        emoji: '❤️',
        title: 'Favorites & Status Badges',
        description:
            'Spot your Favorites, Watched, Watching, Wishlist, On Hold, and Dropped tags right on posters in Explore and More Like This.',
      ),
      WhatsNewItem(
        emoji: '🗓️',
        title: 'Next Episode at a Glance',
        description:
            'TV show pages now surface the next episode or upcoming season right at the top—no scrolling needed.',
      ),
      WhatsNewItem(
        emoji: '🕒',
        title: 'Cleaner Upcoming Seasons',
        description:
            'Announced future seasons without a date yet now show "Upcoming • Release date TBA" instead of empty checkboxes.',
      ),
      WhatsNewItem(
        emoji: '🎬',
        title: 'Cinema Dot Backdrop & Frosted Nav',
        description:
            'Subtle Misty Seafoam micro-dots, minimalist cinema icons, glassy cards, and a frosted blurred navigation bar across every screen.',
      ),
      WhatsNewItem(
        emoji: '🌟',
        title: 'Starring Chips & What\'s New',
        description:
            'See lead actors with photos right inside Details cards, plus revisit release highlights anytime from Profile → What\'s New.',
      ),
    ],
  ),
  WhatsNewRelease(
    version: '1.1.0',
    heroEmoji: '📺',
    headline: 'Returning Shows & Reminders!',
    subtitle: 'Never miss a season premiere or movie drop again.',
    items: [
      WhatsNewItem(
        emoji: '🔁',
        title: 'Returning Series Tracking',
        description:
            'Caught-up continuing shows now display a Returning badge and stay in Shows → Upcoming until new episodes arrive.',
      ),
      WhatsNewItem(
        emoji: '🔔',
        title: '1-Tap Release-Day Alerts',
        description:
            'Turn on release-day reminders straight from Upcoming tabs or show detail pages.',
      ),
      WhatsNewItem(
        emoji: '☁️',
        title: 'Cloud Backup & Restore',
        description:
            'Back up your library privately to Google Drive, Dropbox, or a local .nextep file.',
      ),
    ],
  ),
];

/// Normalizes a version string like `v1.1.1+3` to `1.1.1`.
String normalizeWhatsNewVersion(String rawVersion) {
  var v = rawVersion.trim();
  if (v.startsWith('v') || v.startsWith('V')) {
    v = v.substring(1);
  }
  final plusIndex = v.indexOf('+');
  if (plusIndex != -1) {
    v = v.substring(0, plusIndex);
  }
  return v.trim();
}

/// Returns the matching [WhatsNewRelease] for [installedVersion], falling back
/// to the newest curated entry when the version is ahead of the catalog.
WhatsNewRelease whatsNewForVersion(String installedVersion) {
  final normalized = normalizeWhatsNewVersion(installedVersion);
  for (final release in kWhatsNewCatalog) {
    if (normalizeWhatsNewVersion(release.version) == normalized) {
      return release;
    }
  }
  return kWhatsNewCatalog.first;
}
