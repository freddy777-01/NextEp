import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/backup/backup_models.dart';
import '../../../../core/backup/backup_providers.dart';
import '../../../../core/celebrations/celebration_preferences.dart';
import '../../../../core/database/tables/backup_state_table.dart';
import '../../../../core/notifications/notification_preferences.dart';
import '../../../../core/theme/theme_mode_provider.dart';
import '../../../../core/widgets/nextep_toast.dart';
import '../../../discover/data/genre_preferences_provider.dart';
import '../../../tracking/data/tracking_providers.dart';
import '../../data/profile_cover_provider.dart';

/// Opens NextEp's Backup & Restore sheet for Local `.nextep`, Google Drive, or Dropbox.
Future<void> showBackupRestoreSheet(
  BuildContext context, {
  required BackupProviderType providerType,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _BackupRestoreSheet(providerType: providerType),
  );
}

class _BackupRestoreSheet extends ConsumerStatefulWidget {
  const _BackupRestoreSheet({required this.providerType});

  final BackupProviderType providerType;

  @override
  ConsumerState<_BackupRestoreSheet> createState() =>
      _BackupRestoreSheetState();
}

class _BackupRestoreSheetState extends ConsumerState<_BackupRestoreSheet> {
  final TextEditingController _passphraseController = TextEditingController();
  final TextEditingController _confirmPassphraseController =
      TextEditingController();

  bool _encryptBackup = false;
  bool _obscurePassphrase = true;
  bool _isBusy = false;
  String? _statusMessage;
  String? _errorMessage;

  @override
  void dispose() {
    _passphraseController.dispose();
    _confirmPassphraseController.dispose();
    super.dispose();
  }

  bool get _isCloud => widget.providerType != BackupProviderType.localFile;

  String get _providerTitle => switch (widget.providerType) {
        BackupProviderType.localFile => 'Device Backup (.nextep)',
        BackupProviderType.googleDrive => 'Google Drive Backup',
        BackupProviderType.dropbox => 'Dropbox Backup',
      };

  String get _providerDescription => switch (widget.providerType) {
        BackupProviderType.localFile =>
          'Save or restore your watch history as a .nextep file on this device — works completely offline.',
        BackupProviderType.googleDrive =>
          'Saved in a private hidden space inside your Google Drive. NextEp cannot see or access your other Drive files.',
        BackupProviderType.dropbox =>
          'Saved privately inside a dedicated NextEp folder in your Dropbox. NextEp cannot access your other files.',
      };

  Future<void> _signIn() async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _statusMessage = 'Connecting...';
    });
    try {
      final provider =
          ref.read(backupProviderByTypeProvider(widget.providerType));
      final ok = await provider.signIn();
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = ok ? 'Connected!' : null;
      });
    } on BackupException catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = null;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = null;
        _errorMessage = 'Sign-in failed: $e';
      });
    }
  }

  Future<void> _signOut() async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(backupProviderByTypeProvider(widget.providerType))
          .signOut();
      if (mounted) {
        setState(() {
          _isBusy = false;
          _statusMessage = 'Disconnected.';
        });
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _runBackup() async {
    final passphrase = _encryptBackup ? _passphraseController.text.trim() : '';
    if (_encryptBackup) {
      if (passphrase.length < 6) {
        setState(() {
          _errorMessage = 'Use at least 6 characters for your encryption passphrase.';
        });
        return;
      }
      if (passphrase != _confirmPassphraseController.text.trim()) {
        setState(() {
          _errorMessage = 'Passphrases do not match.';
        });
        return;
      }
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _statusMessage = _encryptBackup
          ? 'Encrypting & packaging .nextep backup...'
          : 'Packaging .nextep backup...';
    });

    File? tempFile;
    try {
      final provider =
          ref.read(backupProviderByTypeProvider(widget.providerType));
      if (!provider.isSignedIn) {
        final signedIn = await provider.signIn();
        if (!signedIn) {
          if (mounted) {
            setState(() {
              _isBusy = false;
              _statusMessage = null;
            });
          }
          return;
        }
      }

      final engine = ref.read(backupEngineProvider);
      final exported = await engine.exportBytes(
        passphrase: _encryptBackup ? passphrase : null,
      );

      final tempDir = await getTemporaryDirectory();
      tempFile = File('${tempDir.path}/$kNextEpBackupFileName');
      await tempFile.writeAsBytes(exported.bytes, flush: true);

      if (mounted) {
        setState(() => _statusMessage = 'Saving backup...');
      }
      final uploaded = await provider.uploadBackup(tempFile);
      await engine.recordBackupSuccess(
        provider: widget.providerType,
        remoteFileId: uploaded.remoteFileId,
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      NextEpToast.show(
        context,
        message:
            'Backed up ${exported.payload.shows.length} titles (${_formatBytes(exported.bytes.length)})',
        icon: Icons.cloud_done_rounded,
      );
    } on BackupException catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = null;
        _errorMessage = e.isCancelled ? null : e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = null;
        _errorMessage = 'Backup failed: $e';
      });
    } finally {
      if (tempFile != null && await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> _runRestore() async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _statusMessage = _isCloud
          ? 'Checking for latest .nextep backup...'
          : 'Select a .nextep backup file...';
    });

    try {
      final provider =
          ref.read(backupProviderByTypeProvider(widget.providerType));
      if (!provider.isSignedIn) {
        final signedIn = await provider.signIn();
        if (!signedIn) {
          if (mounted) {
            setState(() {
              _isBusy = false;
              _statusMessage = null;
            });
          }
          return;
        }
      }

      final downloaded = await provider.downloadLatestBackup();
      if (!mounted) return;
      if (downloaded == null) {
        setState(() {
          _isBusy = false;
          _statusMessage = null;
          _errorMessage = 'No backup file was found in ${widget.providerType.label}.';
        });
        return;
      }

      final engine = ref.read(backupEngineProvider);
      final header = engine.inspectBytes(downloaded.bytes);

      NextEpBackupPayload? payload;
      if (!header.isEncrypted) {
        payload = await engine.decodeBytes(downloaded.bytes);
      } else {
        setState(() => _statusMessage = 'Encrypted backup — waiting for passphrase...');
        payload = await _promptAndDecrypt(downloaded.bytes);
        if (payload == null) {
          if (mounted) {
            setState(() {
              _isBusy = false;
              _statusMessage = null;
            });
          }
          return;
        }
      }

      if (!mounted) return;
      final currentStats = ref.read(profileStatsProvider);
      final restoreMode = await _confirmRestoreConflictDialog(
        backupPayload: payload,
        currentStats: currentStats,
      );
      if (restoreMode == null || !mounted) {
        setState(() {
          _isBusy = false;
          _statusMessage = null;
        });
        return;
      }

      setState(() => _statusMessage = 'Restoring watch history & preferences...');
      await engine.applyRestore(
        payload,
        provider: widget.providerType,
        mode: restoreMode,
        remoteFileId: downloaded.metadata.remoteFileId,
      );

      // Refresh preference providers so restored theme/genres/cover apply immediately.
      ref.invalidate(themeModeProvider);
      ref.invalidate(genrePreferencesProvider);
      ref.invalidate(celebrationSettingsProvider);
      ref.invalidate(notificationSettingsProvider);
      ref.invalidate(profileCoverSettingsProvider);

      if (!mounted) return;
      Navigator.of(context).pop();
      NextEpToast.show(
        context,
        message:
            'Restored ${payload.shows.length} titles & ${payload.watchedEpisodeCount} watched episodes',
        icon: Icons.restore_rounded,
      );
    } on BackupException catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = null;
        _errorMessage = e.isCancelled ? null : e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = null;
        _errorMessage = 'Restore failed: $e';
      });
    }
  }

  Future<NextEpBackupPayload?> _promptAndDecrypt(Uint8List bytes) async {
    final engine = ref.read(backupEngineProvider);
    final passCtrl = TextEditingController();
    String? inlineError;

    try {
      while (mounted) {
        final submitted = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Encrypted .nextep Backup'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter the passphrase used when this backup was created.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Passphrase',
                    errorText: inlineError,
                  ),
                  onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(null),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(passCtrl.text),
                child: const Text('Decrypt'),
              ),
            ],
          ),
        );

        if (submitted == null) return null;
        try {
          return await engine.decodeBytes(bytes, passphrase: submitted);
        } on BackupException catch (e) {
          if (e.isInvalidPassphrase) {
            inlineError = e.message;
            continue;
          }
          rethrow;
        }
      }
      return null;
    } finally {
      passCtrl.dispose();
    }
  }

  Future<BackupRestoreMode?> _confirmRestoreConflictDialog({
    required NextEpBackupPayload backupPayload,
    required ProfileStats currentStats,
  }) {
    var mode = BackupRestoreMode.merge;

    return showDialog<BackupRestoreMode>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          final localTotalTitles =
              currentStats.totalShows + currentStats.totalMovies;

          return AlertDialog(
            title: const Text('Confirm Restore'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Review the backup snapshot before updating this device:',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ComparisonBox(
                    title: 'Backup File',
                    subtitle:
                        'Exported ${_formatDateTime(backupPayload.exportedAt.toLocal())}',
                    lines: [
                      '${backupPayload.tvShowCount} TV shows • ${backupPayload.movieCount} movies',
                      '${backupPayload.watchedEpisodeCount} watched episodes',
                    ],
                  ),
                  const SizedBox(height: 8),
                  _ComparisonBox(
                    title: 'This Device (Current)',
                    subtitle: '$localTotalTitles tracked titles',
                    lines: [
                      '${currentStats.totalShows} TV shows • ${currentStats.totalMovies} movies',
                      '${currentStats.episodesWatched} watched episodes',
                    ],
                  ),
                  const SizedBox(height: 14),
                  RadioGroup<BackupRestoreMode>(
                    groupValue: mode,
                    onChanged: (v) {
                      if (v != null) setDialogState(() => mode = v);
                    },
                    child: const Column(
                      children: [
                        RadioListTile<BackupRestoreMode>(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: BackupRestoreMode.merge,
                          title: Text('Merge (Recommended)'),
                          subtitle: Text(
                            'Keep current titles and add/merge progress from backup',
                          ),
                        ),
                        RadioListTile<BackupRestoreMode>(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: BackupRestoreMode.replace,
                          title: Text('Replace Local Data'),
                          subtitle: Text(
                            'Overwrite current local library with this backup snapshot',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(null),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(mode),
                child: Text(
                  mode == BackupRestoreMode.replace
                      ? 'Replace & Restore'
                      : 'Merge & Restore',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final provider = ref.watch(backupProviderByTypeProvider(widget.providerType));
    final backupState =
        ref.watch(backupStatesProvider).value?[widget.providerType];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  switch (widget.providerType) {
                    BackupProviderType.localFile => Icons.save_alt_rounded,
                    BackupProviderType.googleDrive =>
                      Icons.cloud_upload_outlined,
                    BackupProviderType.dropbox => Icons.folder_shared_outlined,
                  },
                  color: colors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _providerTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _providerDescription,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),

            // Connection & timestamp summary card
            Card(
              color: colors.primaryContainer.withValues(alpha: 0.35),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          provider.isSignedIn
                              ? Icons.check_circle_rounded
                              : Icons.link_off_rounded,
                          size: 18,
                          color: provider.isSignedIn
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            provider.isSignedIn
                                ? (provider.accountLabel ?? 'Connected')
                                : 'Not connected',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (_isCloud)
                          TextButton(
                            onPressed: _isBusy
                                ? null
                                : (provider.isSignedIn ? _signOut : _signIn),
                            child: Text(
                              provider.isSignedIn ? 'Disconnect' : 'Connect',
                            ),
                          ),
                      ],
                    ),
                    if (backupState?.lastBackupAt != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Last backup: ${_formatDateTime(backupState!.lastBackupAt!.toLocal())}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (backupState?.lastRestoreAt != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Last restore: ${_formatDateTime(backupState!.lastRestoreAt!.toLocal())}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Optional zero-knowledge AES-256-GCM passphrase encryption
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              secondary: const Icon(Icons.enhanced_encryption_outlined),
              title: const Text('Protect Backup with a Passphrase'),
              subtitle: const Text(
                'Lock your backup with a password before saving so only you can open it',
              ),
              value: _encryptBackup,
              onChanged: _isBusy
                  ? null
                  : (v) => setState(() {
                        _encryptBackup = v;
                        _errorMessage = null;
                      }),
            ),
            if (_encryptBackup) ...[
              const SizedBox(height: 6),
              TextField(
                controller: _passphraseController,
                obscureText: _obscurePassphrase,
                decoration: InputDecoration(
                  labelText: 'Backup Passphrase (min 6 chars)',
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassphrase
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(
                      () => _obscurePassphrase = !_obscurePassphrase,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _confirmPassphraseController,
                obscureText: _obscurePassphrase,
                decoration: const InputDecoration(
                  labelText: 'Confirm Passphrase',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (_statusMessage != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (_isBusy)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  if (_isBusy) const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isBusy ? null : _runBackup,
                    icon: const Icon(Icons.backup_rounded, size: 19),
                    label: Text(
                      _isCloud ? 'Back Up Now' : 'Export .nextep',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isBusy ? null : _runRestore,
                    icon: const Icon(Icons.restore_rounded, size: 19),
                    label: Text(
                      _isCloud ? 'Restore' : 'Import .nextep',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonBox extends StatelessWidget {
  const _ComparisonBox({
    required this.title,
    required this.subtitle,
    required this.lines,
  });

  final String title;
  final String subtitle;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          for (final line in lines)
            Text(line, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  return '${(kb / 1024).toStringAsFixed(2)} MB';
}

String _formatDateTime(DateTime dt) {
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
  return '${months[dt.month - 1]} ${dt.day}, ${dt.year} • $hh:$mm';
}
