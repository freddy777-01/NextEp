import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/updates/update_providers.dart';

/// Displays NextEp & FEMAG branding, privacy links, and required TMDB/TheTVDB attributions.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  static const String _tmdbUrl = 'https://www.themoviedb.org/';
  static const String _tvdbUrl = 'https://thetvdb.com/';
  static const String _websiteUrl = 'https://freddy777-01.github.io/NextEp/';
  static const String _privacyUrl =
      'https://freddy777-01.github.io/NextEp/privacy.html';
  static const String _githubUrl = 'https://github.com/freddy777-01/NextEp';

  Future<void> _openUrl(BuildContext context, String rawUrl) async {
    final uri = Uri.parse(rawUrl);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $rawUrl')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final appVersion = ref.watch(packageInfoProvider).value?.version ?? '1.1.1';
    final logoAsset = isDark
        ? 'assets/branding/nextep_logo_play_next.png'
        : 'assets/branding/nextep_logo_play_next_light.png';

    return Scaffold(
      appBar: AppBar(title: const Text('About & Attributions')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        border: Border.all(color: colors.outline),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Image.asset(
                        logoAsset,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.play_circle_filled_rounded,
                          size: 40,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'NextEp',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'BY FEMAG',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onPrimaryContainer,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Version $appVersion • Local-first TV & movie tracker',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _AboutSectionLabel(
            title: 'Metadata Attributions',
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: const Icon(Icons.movie_filter_outlined),
                  ),
                  title: const Text('The Movie Database (TMDB)'),
                  subtitle: const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'This product uses the TMDB API but is not endorsed or certified by TMDB.',
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  isThreeLine: true,
                  onTap: () => _openUrl(context, _tmdbUrl),
                ),
                const Divider(),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: const Icon(Icons.live_tv_outlined),
                  ),
                  title: const Text('TheTVDB'),
                  subtitle: const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'TV series metadata and episode guide support powered by TheTVDB.com.',
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  isThreeLine: true,
                  onTap: () => _openUrl(context, _tvdbUrl),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _AboutSectionLabel(
            title: 'Links & Privacy',
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.public_outlined),
                  title: const Text('NextEp Website'),
                  subtitle: const Text('freddy777-01.github.io/NextEp'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openUrl(context, _websiteUrl),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  subtitle: const Text(
                    'Your watch history stays private on your device',
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openUrl(context, _privacyUrl),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.code_rounded),
                  title: const Text('GitHub Repository'),
                  subtitle: const Text('github.com/freddy777-01/NextEp'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openUrl(context, _githubUrl),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutSectionLabel extends StatelessWidget {
  const _AboutSectionLabel({required this.title, required this.color});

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
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
      ),
    );
  }
}
