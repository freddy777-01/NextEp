import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/backup/backup_providers.dart';
import '../../../core/celebrations/celebration_preferences.dart';
import '../../../core/celebrations/celebration_sound_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/database/tables/backup_state_table.dart';
import '../../../core/database/tables/shows_table.dart';
import '../../../core/metadata/models/media_genres.dart';
import '../../../core/metadata/tmdb/tmdb_image_config.dart';
import '../../../core/notifications/notification_preferences.dart';
import '../../../core/notifications/notification_providers.dart';
import '../../../core/notifications/reminder_planner.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/updates/update_models.dart';
import '../../../core/updates/update_providers.dart';
import '../../../core/widgets/nextep_toast.dart';
import '../../discover/data/genre_preferences_provider.dart';
import '../../discover/presentation/widgets/genre_picker_sheet.dart';
import '../../../core/updates/whats_new_catalog.dart';
import '../../tracking/data/tracking_providers.dart';
import '../data/profile_cover_provider.dart';
import 'widgets/app_update_sheet.dart';
import 'widgets/backup_restore_sheet.dart';
import 'widgets/profile_cover_picker_sheet.dart';
import 'widgets/whats_new_modal.dart';

/// Profile tab combining local watch statistics, library overview,
/// appearance, personalization, celebrations, granular notifications, and attributions.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stats = ref.watch(profileStatsProvider);
    final coverSettings = ref.watch(profileCoverSettingsProvider);
    final resolvedCover = ref.watch(resolvedProfileCoverProvider);
    final themeMode = ref.watch(themeModeProvider);
    final genrePrefs = ref.watch(genrePreferencesProvider);
    final celebrationSettings = ref.watch(celebrationSettingsProvider);
    final notifSettings = ref.watch(notificationSettingsProvider);
    final plannedReminders = ref.watch(plannedRemindersProvider);
    final backupStates = ref.watch(backupStatesProvider).value ?? const {};
    final updaterCaps = ref.watch(updaterCapabilitiesProvider).value;
    final updateState = ref.watch(appUpdateControllerProvider);
    final packageInfo = ref.watch(packageInfoProvider).value;
    final config = ref.watch(appConfigProvider);
    final isDark = theme.brightness == Brightness.dark;
    final logoAsset = isDark
        ? 'assets/branding/nextep_logo_play_next.png'
        : 'assets/branding/nextep_logo_play_next_light.png';

    final selectedGenreLabels = genrePrefs.favoriteGenreKeys
        .map(MediaGenres.byKey)
        .whereType<MediaGenre>()
        .map((g) => g.label)
        .toList()
      ..sort();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _ProfileHeroSliverBar(
            displayName: coverSettings.displayName,
            logoAsset: logoAsset,
            resolvedCover: resolvedCover,
            onEditCover: () => showProfileCoverPickerSheet(context),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Compact local watch stats bar directly beneath the cinematic cover
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: _StatTile(
                            value: '${stats.episodesWatched}',
                            label: 'Episodes',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _StatTile(
                            value: '${stats.moviesWatched}',
                            label: 'Movies',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _StatTile(
                            value: '${stats.totalShows}',
                            label: 'Shows',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _StatTile(
                            value: '${stats.favoritesCount}',
                            label: 'Favorites',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
          _SectionLabel(title: 'Library', color: colors.onSurfaceVariant),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.video_library_outlined),
                  title: const Text('All Tracked Titles'),
                  subtitle: Text(
                    '${stats.totalShows} shows • ${stats.totalMovies} movies',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.library),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ShowStatus.values
                        .map(
                          (status) => ActionChip(
                            label: Text(
                              '${status.label} (${stats.statusCounts[status] ?? 0})',
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => context.push(
                              '${AppRoutes.library}?status=${status.storageKey}',
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionLabel(
            title: 'Personalization & Celebrations',
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Favorite Genres'),
                  subtitle: Text(
                    selectedGenreLabels.isEmpty
                        ? 'Tap to pick genres for "You May Like"'
                        : selectedGenreLabels.join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showGenrePickerSheet(context, ref),
                ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.celebration_outlined),
                  title: const Text('Celebration Burst Animations'),
                  subtitle: const Text(
                    'Confetti burst when completing movies, seasons & series',
                  ),
                  value: celebrationSettings.confettiEnabled,
                  onChanged: ref
                      .read(celebrationSettingsProvider.notifier)
                      .setConfettiEnabled,
                ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_outlined),
                  title: const Text('Celebration Sound Effects'),
                  subtitle: const Text(
                    'Play a chime without pausing your music',
                  ),
                  value: celebrationSettings.soundEnabled,
                  onChanged: ref
                      .read(celebrationSettingsProvider.notifier)
                      .setSoundEnabled,
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.play_circle_outline, color: colors.primary),
                  title: const Text('Preview Celebration'),
                  subtitle: const Text('Test the confetti burst & sound'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => triggerCelebration(
                    context,
                    ref,
                    intensity: CelebrationIntensity.grand,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionLabel(title: 'Appearance', color: colors.onSurfaceVariant),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Theme Mode',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    themeMode == ThemeMode.system
                        ? 'Following device theme (system is currently ${MediaQuery.platformBrightnessOf(context) == Brightness.dark ? 'Dark' : 'Light'}).'
                        : 'Misty Seafoam & Pebble Gray palette.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          label: Text('System'),
                          icon: Icon(Icons.brightness_auto_outlined, size: 18),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          label: Text('Light'),
                          icon: Icon(Icons.light_mode_outlined, size: 18),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                          icon: Icon(Icons.dark_mode_outlined, size: 18),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (selection) {
                        if (selection.isEmpty) return;
                        ref
                            .read(themeModeProvider.notifier)
                            .setThemeMode(selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _SectionLabel(
            title: 'Notifications',
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          _ReleaseRemindersCard(
            settings: notifSettings,
            plannedReminders: plannedReminders,
          ),
          const SizedBox(height: 24),
          _SectionLabel(
            title: 'Backup & Restore',
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.save_alt_rounded),
                  title: const Text('Device Backup (.nextep)'),
                  subtitle: Text(
                    backupStates[BackupProviderType.localFile]?.lastBackupAt !=
                            null
                        ? 'Last export: ${_formatBackupStamp(backupStates[BackupProviderType.localFile]!.lastBackupAt!.toLocal())}'
                        : 'Save or restore a backup file offline',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showBackupRestoreSheet(
                    context,
                    providerType: BackupProviderType.localFile,
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Google Drive'),
                  subtitle: Text(
                    backupStates[BackupProviderType.googleDrive]
                                ?.lastBackupAt !=
                            null
                        ? 'Last backup: ${_formatBackupStamp(backupStates[BackupProviderType.googleDrive]!.lastBackupAt!.toLocal())}'
                        : 'Private hidden backup in your Drive',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showBackupRestoreSheet(
                    context,
                    providerType: BackupProviderType.googleDrive,
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.folder_shared_outlined),
                  title: const Text('Dropbox'),
                  subtitle: Text(
                    backupStates[BackupProviderType.dropbox]?.lastBackupAt !=
                            null
                        ? 'Last backup: ${_formatBackupStamp(backupStates[BackupProviderType.dropbox]!.lastBackupAt!.toLocal())}'
                        : 'Private backup in your Dropbox',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showBackupRestoreSheet(
                    context,
                    providerType: BackupProviderType.dropbox,
                  ),
                ),
              ],
            ),
          ),
          if (kDebugMode && !config.isProd) ...[
            const SizedBox(height: 24),
            _SectionLabel(title: 'Environment', color: colors.onSurfaceVariant),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.layers_outlined),
                    title: const Text('Build Flavor'),
                    trailing: Text(
                      config.flavor.displayName,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const Divider(),
                  _ConfigStatusTile(
                    icon: Icons.movie_outlined,
                    title: 'TMDB API',
                    configured: config.hasTmdbCredentials,
                  ),
                  const Divider(),
                  _ConfigStatusTile(
                    icon: Icons.tv_outlined,
                    title: 'TheTVDB API',
                    configured: config.hasTvdbCredentials,
                  ),
                  const Divider(),
                  _ConfigStatusTile(
                    icon: Icons.folder_shared_outlined,
                    title: 'Dropbox App Key',
                    configured: config.hasDropboxCredentials,
                  ),
                  const Divider(),
                  _ConfigStatusTile(
                    icon: Icons.cloud_outlined,
                    title: 'Google Drive OAuth',
                    configured: config.hasGoogleDriveCredentials,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          _SectionLabel(title: 'About', color: colors.onSurfaceVariant),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                if (updaterCaps?.supported == true) ...[
                  ListTile(
                    leading: Icon(
                      Icons.system_update_rounded,
                      color: updateState.hasUpdate ? colors.primary : null,
                    ),
                    title: const Text('App Updates'),
                    subtitle: Text(
                      switch (updateState.stage) {
                        UpdateStage.checking => 'Checking for updates...',
                        UpdateStage.downloading => 'Downloading update...',
                        UpdateStage.verifying => 'Verifying download...',
                        _ => updateState.hasUpdate
                            ? 'Update ${updateState.availableUpdate!.tagName} available — tap to install'
                            : (updateState.errorMessage ??
                                updateState.statusMessage ??
                                'Check for new NextEp versions (v${packageInfo?.version ?? '1.0.0'})'),
                      },
                    ),
                    trailing: updateState.stage == UpdateStage.checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : updateState.hasUpdate
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  updateState.availableUpdate!.tagName,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            : const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      if (updateState.hasUpdate) {
                        await showAppUpdateSheet(context);
                        return;
                      }
                      await ref
                          .read(appUpdateControllerProvider.notifier)
                          .checkForUpdates(silent: false);
                      if (!context.mounted) return;
                      final after = ref.read(appUpdateControllerProvider);
                      if (after.hasUpdate) {
                        await showAppUpdateSheet(context);
                      } else if (after.errorMessage == null) {
                        NextEpToast.show(
                          context,
                          message: after.statusMessage ??
                              'NextEp is up to date',
                          icon: Icons.check_circle_outline_rounded,
                        );
                      }
                    },
                  ),
                  const Divider(),
                ],
                ListTile(
                  leading: Icon(
                    Icons.auto_awesome_rounded,
                    color: colors.primary,
                  ),
                  title: const Text('What\'s New'),
                  subtitle: Text(
                    packageInfo != null
                        ? 'See what\'s new in v${packageInfo.version}'
                        : 'See the latest highlights & improvements',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    final version = packageInfo?.version ??
                        kWhatsNewCatalog.first.version;
                    showWhatsNewModal(
                      context,
                      release: whatsNewForVersion(version),
                      installedVersion: version,
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About & Attributions'),
                  subtitle: Text(
                    packageInfo != null
                        ? 'NextEp v${packageInfo.version} by FEMAG • TMDB & TheTVDB credits'
                        : 'NextEp by FEMAG • TMDB & TheTVDB credits',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.about),
                ),
              ],
            ),
          ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeroSliverBar extends StatelessWidget {
  const _ProfileHeroSliverBar({
    required this.displayName,
    required this.logoAsset,
    required this.resolvedCover,
    required this.onEditCover,
  });

  final String displayName;
  final String logoAsset;
  final ResolvedProfileCover? resolvedCover;
  final VoidCallback onEditCover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final topPadding = MediaQuery.paddingOf(context).top;

    final artworkUrl = resolvedCover == null
        ? null
        : (TmdbImageConfig.backdropUrl(
              resolvedCover!.backdropPath,
              size: 'w780',
            ) ??
            TmdbImageConfig.posterUrl(
              resolvedCover!.posterPath,
              size: 'w500',
            ));

    return SliverAppBar(
      expandedHeight: 242,
      pinned: true,
      stretch: true,
      automaticallyImplyLeading: false,
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Material(
            color: artworkUrl != null
                ? const Color(0xAA182120)
                : colors.primaryContainer.withValues(alpha: 0.9),
            shape: StadiumBorder(
              side: BorderSide(
                color: artworkUrl != null
                    ? const Color(0x55EEF5F5)
                    : colors.primary.withValues(alpha: 0.5),
              ),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onEditCover,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.wallpaper_rounded,
                      size: 15,
                      color: artworkUrl != null
                          ? AppColors.darkPrimary
                          : colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Edit Cover',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: artworkUrl != null
                            ? const Color(0xFFEEF5F5)
                            : colors.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final isCollapsed =
              constraints.biggest.height <= topPadding + kToolbarHeight + 28;
          return FlexibleSpaceBar(
            collapseMode: CollapseMode.parallax,
            titlePadding: const EdgeInsets.only(left: 16, bottom: 16),
            title: isCollapsed
                ? Text(
                    'Profile',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  )
                : null,
            background: Stack(
          fit: StackFit.expand,
          children: [
            // Full-bleed movie/show backdrop OR artistic Misty Seafoam wave canvas
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              child: artworkUrl != null
                  ? Image.network(
                      artworkUrl,
                      key: ValueKey(artworkUrl),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      errorBuilder: (_, _, _) =>
                          _SeafoamHeroCanvas(isDark: isDark),
                    )
                  : _SeafoamHeroCanvas(
                      key: ValueKey('seafoam_$isDark'),
                      isDark: isDark,
                    ),
            ),

            // Top readability scrim for status bar + Edit Cover pill
            if (artworkUrl != null)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [
                      Color(0x99121A19),
                      Color(0x00121A19),
                    ],
                  ),
                ),
              ),

            // Seamless bottom scrim melting into the active Light/Dark surface
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.35, 0.78, 1.0],
                  colors: [
                    colors.surface.withValues(alpha: 0.0),
                    colors.surface.withValues(alpha: 0.72),
                    colors.surface,
                  ],
                ),
              ),
            ),

            // Subtle cinema cover credit badge (top-left beneath status bar)
            if (resolvedCover != null)
              Positioned(
                left: 16,
                top: topPadding + 14,
                right: 136,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x99182120),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          resolvedCover!.isAuto
                              ? Icons.auto_awesome_rounded
                              : Icons.movie_filter_outlined,
                          size: 13,
                          color: AppColors.darkPrimary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            resolvedCover!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFEEF5F5),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Bottom identity bar overlapping the blended scrim
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: GestureDetector(
                onTap: onEditCover,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x280B1110),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Transform.scale(
                        scale: 1.12,
                        child: Image.asset(
                          logoAsset,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: colors.primaryContainer,
                            child: Icon(
                              Icons.person_rounded,
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Local-first • Stored on this device',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
        },
      ),
    );
  }
}

/// Abstract layered Misty Seafoam wave canvas shown when no movie cover is set.
class _SeafoamHeroCanvas extends StatelessWidget {
  const _SeafoamHeroCanvas({
    required this.isDark,
    super.key,
  });

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SeafoamWavePainter(isDark: isDark),
      size: Size.infinite,
    );
  }
}

class _SeafoamWavePainter extends CustomPainter {
  const _SeafoamWavePainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final bgRect = Offset.zero & size;
    final baseGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? const [Color(0xFF1D2C2A), Color(0xFF283D3A), Color(0xFF182120)]
          : const [Color(0xFFD5E7E3), Color(0xFFEAF3F1), Color(0xFFF6F9F8)],
    );
    canvas.drawRect(bgRect, Paint()..shader = baseGradient.createShader(bgRect));

    // Soft ambient radial Seafoam glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.55, -0.45),
        radius: 0.9,
        colors: [
          (isDark ? AppColors.darkPrimary : AppColors.lightPrimary)
              .withValues(alpha: isDark ? 0.28 : 0.34),
          Colors.transparent,
        ],
      ).createShader(bgRect);
    canvas.drawRect(bgRect, glowPaint);

    // Layered smooth waves
    final wave1 = Path()
      ..moveTo(0, size.height * 0.56)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.38,
        size.width * 0.58,
        size.height * 0.52,
      )
      ..quadraticBezierTo(
        size.width * 0.84,
        size.height * 0.64,
        size.width,
        size.height * 0.44,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      wave1,
      Paint()
        ..color = (isDark ? AppColors.darkPrimary : AppColors.lightPrimary)
            .withValues(alpha: isDark ? 0.14 : 0.18),
    );

    final wave2 = Path()
      ..moveTo(0, size.height * 0.68)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.82,
        size.width * 0.70,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.52,
        size.width,
        size.height * 0.64,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      wave2,
      Paint()
        ..color = (isDark ? AppColors.darkSecondary : AppColors.lightSecondary)
            .withValues(alpha: isDark ? 0.16 : 0.22),
    );
  }

  @override
  bool shouldRepaint(covariant _SeafoamWavePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
    required this.color,
  });

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _ConfigStatusTile extends StatelessWidget {
  const _ConfigStatusTile({
    required this.icon,
    required this.title,
    required this.configured,
  });

  final IconData icon;
  final String title;
  final bool configured;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: configured
              ? colors.primaryContainer
              : colors.surfaceContainer,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: configured ? colors.primary : colors.outline,
          ),
        ),
        child: Text(
          configured ? 'Configured' : 'Not set',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: configured
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}

String _formatBackupStamp(DateTime dt) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${months[dt.month - 1]} ${dt.day} • $hh:$mm';
}

class _ReleaseRemindersCard extends ConsumerWidget {
  const _ReleaseRemindersCard({
    required this.settings,
    required this.plannedReminders,
  });

  final NotificationSettings settings;
  final List<ScheduledReminder> plannedReminders;

  Future<void> _toggleEnabled(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    final controller = ref.read(notificationSettingsProvider.notifier);
    if (!value) {
      await controller.setEnabled(false);
      if (context.mounted) {
        NextEpToast.show(
          context,
          message: 'Release notifications turned off',
          icon: Icons.notifications_off_outlined,
        );
      }
      return;
    }

    final granted =
        await ref.read(notificationServiceProvider).requestPermissions();
    if (!granted) {
      if (context.mounted) {
        NextEpToast.show(
          context,
          message: 'Notification permission denied in system settings',
          icon: Icons.notifications_paused_outlined,
        );
      }
      return;
    }

    await controller.setEnabled(true);
    if (context.mounted) {
      NextEpToast.show(
        context,
        message: 'Release notifications enabled on this device',
        icon: Icons.notifications_active_outlined,
      );
    }
  }

  Future<void> _pickTime({
    required BuildContext context,
    required TimeOfDay initial,
    required Future<void> Function(TimeOfDay) onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null) {
      await onPicked(picked);
    }
  }

  String _activeSummary() {
    final tvCount = plannedReminders
        .where(
          (r) =>
              r.category == ReminderCategory.tvDayBefore ||
              r.category == ReminderCategory.tvReleaseDay,
        )
        .length;
    final movieCount = plannedReminders
        .where(
          (r) =>
              r.category == ReminderCategory.movieWeekBefore ||
              r.category == ReminderCategory.movieDayBefore ||
              r.category == ReminderCategory.movieReleaseDay,
        )
        .length;
    final digestCount = plannedReminders
        .where((r) => r.category == ReminderCategory.weeklyDigest)
        .length;

    if (plannedReminders.isEmpty) {
      return '${settings.enabledTypeCount} alert types active • 0 upcoming in next 30 days';
    }
    final parts = <String>[
      if (tvCount > 0) '$tvCount TV',
      if (movieCount > 0) '$movieCount Movie',
      if (digestCount > 0) '$digestCount Digest',
    ];
    return '${plannedReminders.length} scheduled (${parts.join(', ')})';
  }

  String _enabledTypesTestBody() {
    final active = <String>[
      if (settings.tvEpisodeDayBefore) 'TV 1-day before',
      if (settings.tvEpisodeReleaseDay) 'TV airs today',
      if (settings.movieWeekBefore) 'Movies 1-week before',
      if (settings.movieDayBefore) 'Movies 1-day before',
      if (settings.movieReleaseDay) 'Movies out today',
      if (settings.weeklyDigest) 'Weekly digest',
    ];
    if (active.isEmpty) {
      return 'Enable at least one notification type below to receive scheduled alerts.';
    }
    return 'Active alerts: ${active.join(', ')}.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = ref.read(notificationSettingsProvider.notifier);
    final localizations = MaterialLocalizations.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Local Release Notifications'),
            subtitle: Text(
              settings.enabled
                  ? _activeSummary()
                  : 'Choose which TV, movie & digest alerts you want — 100% offline',
            ),
            value: settings.enabled,
            onChanged: (value) => _toggleEnabled(context, ref, value),
          ),
          if (settings.enabled) ...[
            const Divider(),
            _NotificationGroupHeader(label: 'TV Shows', colors: colors),
            SwitchListTile(
              dense: true,
              title: const Text('TV Episodes • 1 Day Before'),
              subtitle: const Text('Alert the evening before an episode airs'),
              value: settings.tvEpisodeDayBefore,
              onChanged: controller.setTvEpisodeDayBefore,
            ),
            SwitchListTile(
              dense: true,
              title: const Text('TV Episodes • Airs Today'),
              subtitle: const Text('Morning alert when a new episode drops'),
              value: settings.tvEpisodeReleaseDay,
              onChanged: controller.setTvEpisodeReleaseDay,
            ),
            const Divider(),
            _NotificationGroupHeader(label: 'Movies', colors: colors),
            SwitchListTile(
              dense: true,
              title: const Text('Movies • 1 Week Before'),
              subtitle: const Text('Early heads-up 7 days before release'),
              value: settings.movieWeekBefore,
              onChanged: controller.setMovieWeekBefore,
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Movies • 1 Day Before'),
              subtitle: const Text('Alert the day before your Watch List movie'),
              value: settings.movieDayBefore,
              onChanged: controller.setMovieDayBefore,
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Movies • Out Today'),
              subtitle: const Text('Release-day alert when ready to watch'),
              value: settings.movieReleaseDay,
              onChanged: controller.setMovieReleaseDay,
            ),
            const Divider(),
            _NotificationGroupHeader(label: 'Weekly Summary', colors: colors),
            SwitchListTile(
              dense: true,
              title: const Text('Weekly Watch List Digest'),
              subtitle: const Text(
                'Sunday 7:00 PM recap of releases in the coming week',
              ),
              value: settings.weeklyDigest,
              onChanged: controller.setWeeklyDigest,
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.nights_stay_outlined, size: 16),
                    label: Text(
                      'Advance alert: ${localizations.formatTimeOfDay(settings.dayBeforeTime)}',
                    ),
                    onPressed: () => _pickTime(
                      context: context,
                      initial: settings.dayBeforeTime,
                      onPicked: controller.setDayBeforeTime,
                    ),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.wb_sunny_outlined, size: 16),
                    label: Text(
                      'Release day: ${localizations.formatTimeOfDay(settings.releaseTime)}',
                    ),
                    onPressed: () => _pickTime(
                      context: context,
                      initial: settings.releaseTime,
                      onPicked: controller.setReleaseTime,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.send_outlined, color: colors.primary),
              title: const Text('Send Test Notification'),
              subtitle: const Text(
                'Verify your enabled notification types on this device',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                await ref.read(notificationServiceProvider).sendTestNotification(
                      customTitle: 'NextEp Notifications Active',
                      customBody: _enabledTypesTestBody(),
                    );
                if (context.mounted) {
                  NextEpToast.show(
                    context,
                    message: 'Test notification sent',
                    icon: Icons.notifications_active_rounded,
                  );
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationGroupHeader extends StatelessWidget {
  const _NotificationGroupHeader({
    required this.label,
    required this.colors,
  });

  final String label;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
      ),
    );
  }
}
