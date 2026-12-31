import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/updates/update_models.dart';
import '../../../../core/updates/update_providers.dart';

/// Opens the Misty Seafoam GitHub Release update sheet showing changelog,
/// download progress, SHA-256 verification status, and 1-tap install action.
Future<void> showAppUpdateSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _AppUpdateSheet(),
  );
}

class _AppUpdateSheet extends ConsumerWidget {
  const _AppUpdateSheet();

  String _formatMb(int bytes) {
    if (bytes <= 0) return '0.0 MB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(appUpdateControllerProvider);
    final controller = ref.read(appUpdateControllerProvider.notifier);
    final update = state.availableUpdate;

    if (update == null) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_rounded, color: colors.primary, size: 42),
            const SizedBox(height: 12),
            Text(
              'NextEp is Up to Date',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              state.statusMessage ??
                  'You already have the latest GitHub Release installed.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    }

    final isDownloading = state.stage == UpdateStage.downloading;
    final isVerifying = state.stage == UpdateStage.verifying;
    final isInstalling = state.stage == UpdateStage.installing;
    final needsPermission = state.stage == UpdateStage.needsPermission;
    final hasCachedApk = state.downloadedApkPath != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.paddingOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.system_update_rounded,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Update Available',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        state.currentVersion != null
                            ? 'v${state.currentVersion} → ${update.tagName}'
                            : update.tagName,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Package details strip
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (update.formattedApkSize.isNotEmpty)
                  _MetaPill(
                    icon: Icons.android_rounded,
                    label: update.formattedApkSize,
                  ),
                if (update.sha256Asset != null)
                  const _MetaPill(
                    icon: Icons.verified_user_outlined,
                    label: 'Verified Download',
                  ),
                const _MetaPill(
                  icon: Icons.save_outlined,
                  label: 'Keeps All Watch Data',
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Release notes card
            if (update.releaseNotes.isNotEmpty) ...[
              Text(
                'WHAT\'S NEW',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 200),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    update.releaseNotes,
                    style: theme.textTheme.bodySmall?.copyWith(
                      height: 1.45,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Progress / verification indicator
            if (isDownloading || isVerifying || isInstalling) ...[
              LinearProgressIndicator(
                value: isDownloading ? state.downloadFraction : null,
                borderRadius: BorderRadius.circular(999),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isDownloading
                          ? 'Downloading ${_formatMb(state.receivedBytes)}'
                              '${state.totalBytes > 0 ? ' / ${_formatMb(state.totalBytes)}' : ''}'
                          : (state.statusMessage ?? 'Preparing update...'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isDownloading)
                    TextButton(
                      onPressed: controller.cancelDownload,
                      child: const Text('Cancel'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],

            if (needsPermission) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'One-Time Android Permission Needed',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Enable "Allow from this source" for NextEp once, then return and tap Install Update.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: controller.openInstallPermissionSettings,
                      icon: const Icon(Icons.settings_outlined, size: 18),
                      label: const Text('Open Install Permission'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (state.statusMessage != null &&
                !isDownloading &&
                !isVerifying &&
                !isInstalling &&
                !needsPermission) ...[
              Text(
                state.statusMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
            ],

            if (state.errorMessage != null) ...[
              Text(
                state.errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Primary action row
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: state.isBusy
                        ? null
                        : (update.apkAsset != null
                            ? controller.downloadAndInstall
                            : () => _openReleaseInBrowser(update.htmlUrl)),
                    icon: Icon(
                      hasCachedApk
                          ? Icons.install_mobile_rounded
                          : Icons.download_rounded,
                      size: 19,
                    ),
                    label: Text(
                      hasCachedApk
                          ? 'Install Update'
                          : (update.apkAsset != null
                              ? 'Update Now'
                              : 'View on GitHub'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Secondary actions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: state.isBusy
                      ? null
                      : () async {
                          await controller.skipCurrentUpdate();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                  child: const Text('Skip Version'),
                ),
                TextButton.icon(
                  onPressed: () => _openReleaseInBrowser(update.htmlUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 15),
                  label: const Text('GitHub'),
                ),
                TextButton(
                  onPressed: () {
                    controller.dismissBanner();
                    Navigator.of(context).pop();
                  },
                  child: const Text('Later'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openReleaseInBrowser(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact non-intrusive Misty Seafoam banner shown at the bottom of the app
/// shell (above the bottom navigation bar) when a new GitHub Release is detected.
class AppUpdateBanner extends ConsumerWidget {
  const AppUpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appUpdateControllerProvider);
    final update = state.availableUpdate;

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      child: (!state.showBanner || update == null)
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Material(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => showAppUpdateSheet(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.system_update_rounded,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'NextEp ${update.tagName} is ready',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Tap to view release notes & update in-app',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => ref
                              .read(appUpdateControllerProvider.notifier)
                              .dismissBanner(),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
