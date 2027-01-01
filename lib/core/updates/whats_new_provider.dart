import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_providers.dart';
import '../preferences/preferences_provider.dart';
import 'update_providers.dart';
import 'whats_new_catalog.dart';

/// Persists which version's "What's New" modal the user has already seen and
/// determines whether the modal should auto-open once after an app update.
class WhatsNewController {
  const WhatsNewController(this._ref);

  static const String lastSeenVersionKey = 'nextep_last_seen_whats_new_version';

  final Ref _ref;

  /// Checks once per app session whether the user just updated to a newer
  /// version and returns the [WhatsNewRelease] to show (or `null` if already
  /// seen or if this is a brand-new install with no existing user state).
  Future<({WhatsNewRelease release, String installedVersion})?>
      checkPendingOnStartup() async {
    final prefs = _ref.read(sharedPreferencesProvider);
    final packageInfo = await _ref.read(packageInfoProvider.future);
    final currentVersion = normalizeWhatsNewVersion(packageInfo.version);
    if (currentVersion.isEmpty) return null;

    final lastSeenRaw = prefs.getString(lastSeenVersionKey);
    final lastSeen =
        lastSeenRaw != null ? normalizeWhatsNewVersion(lastSeenRaw) : null;

    // Already shown for this installed version.
    if (lastSeen == currentVersion) {
      return null;
    }

    // If upgrading from a previous version that already tracked What's New,
    // always show the new release highlights once.
    if (lastSeen != null && lastSeen.isNotEmpty) {
      return (
        release: whatsNewForVersion(currentVersion),
        installedVersion: currentVersion,
      );
    }

    // `lastSeen == null`: distinguish an existing user upgrading from v1.0/v1.1.0
    // (before What's New existed) from a brand-new fresh install.
    final hasPriorPreferences = prefs.getKeys().any(
          (k) => k != lastSeenVersionKey,
        );
    var hasTrackedShows = false;
    if (!hasPriorPreferences) {
      try {
        final db = _ref.read(appDatabaseProvider);
        final shows = await db.select(db.shows).get();
        hasTrackedShows = shows.isNotEmpty;
      } catch (_) {
        hasTrackedShows = false;
      }
    }

    if (hasPriorPreferences || hasTrackedShows) {
      return (
        release: whatsNewForVersion(currentVersion),
        installedVersion: currentVersion,
      );
    }

    // Brand-new install: record the current version quietly so the user lands
    // straight into NextEp cleanly (they can still open What's New in Profile).
    await markVersionSeen(currentVersion);
    return null;
  }

  /// Marks [version] as seen so the What's New modal will not auto-open again
  /// until the user updates to a newer version.
  Future<void> markVersionSeen(String version) async {
    final normalized = normalizeWhatsNewVersion(version);
    if (normalized.isEmpty) return;
    final prefs = _ref.read(sharedPreferencesProvider);
    await prefs.setString(lastSeenVersionKey, normalized);
  }
}

final whatsNewControllerProvider = Provider<WhatsNewController>((ref) {
  return WhatsNewController(ref);
});
