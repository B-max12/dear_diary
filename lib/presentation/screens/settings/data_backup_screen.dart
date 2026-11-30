import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../../services/google/google_auth_service.dart';
import '../../../services/google/google_drive_backup_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_providers.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/gratitude_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../providers/media_providers.dart';
import '../../providers/notebook_providers.dart';
import '../../providers/session_provider.dart';
import '../../providers/theme_providers.dart';

/// StoryPad-inspired `Settings → Data & Backup` hub:
/// Google Drive Cloud Backup (with snapshot history & restore),
/// Media Upload Policy, Export / Smart Import, E2EE Vault,
/// Storage Management, and Media Compression quality.
class DataBackupScreen extends ConsumerStatefulWidget {
  const DataBackupScreen({super.key});

  @override
  ConsumerState<DataBackupScreen> createState() => _DataBackupScreenState();
}

class _DataBackupScreenState extends ConsumerState<DataBackupScreen> {
  bool _busy = false;
  DateTime? _lastBackup;
  List<DriveBackupMetadata> _snapshots = const [];

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final last = await GoogleDriveBackupService.instance.getLastBackupTime();
    List<DriveBackupMetadata> list = const [];
    if (GoogleAuthService.instance.isSignedIn) {
      try {
        list = await GoogleDriveBackupService.instance.listBackups();
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _lastBackup = last;
        _snapshots = list;
      });
    }
  }

  Future<void> _backupNow() async {
    setState(() => _busy = true);
    final custom = ref.read(appCustomizationsProvider);
    final includeMedia = custom.mediaSyncPolicy != MediaSyncPolicy.textOnly;
    try {
      if (custom.mediaSyncPolicy == MediaSyncPolicy.wifiOnly && includeMedia) {
        final connection = await Connectivity().checkConnectivity();
        if (!connection.contains(ConnectivityResult.wifi) && !connection.contains(ConnectivityResult.ethernet)) {
          throw StateError('Connect to Wi-Fi or choose Wi-Fi & Mobile Data.');
        }
      }
      final db = ref.read(appDatabaseProvider);
      final meta = await GoogleDriveBackupService.instance.createBackup(
        db,
        owner: ref.read(sessionReaderProvider).currentUserId!,
        includeMedia: includeMedia,
      );
      await _loadStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backed up to Google Drive (${(meta.sizeBytes / 1024).toStringAsFixed(1)} KB).',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openRestoreSheet() async {
    if (!GoogleAuthService.isSupportedPlatform) return;
    setState(() => _busy = true);
    try {
      if (!GoogleAuthService.instance.isSignedIn) {
        await GoogleAuthService.instance.signIn(
          scopes: GoogleAuthService.driveScopes,
        );
      }
      final list = await GoogleDriveBackupService.instance.listBackups();
      if (!mounted) return;
      setState(() => _snapshots = list);
      if (list.isEmpty) {
        final email = GoogleAuthService.instance.currentUser?.email ?? 'this account';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No Google Drive backups found for $email.')),
        );
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.65,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Text(
                    'Restore from Google Drive (${list.length})',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final snap = list[i];
                      return ListTile(
                        leading: const Icon(Icons.cloud_download_outlined),
                        title: Text(
                          snap.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${DiaryDateFormat.shortDate(snap.createdAt)} · ${(snap.sizeBytes / 1024).toStringAsFixed(1)} KB',
                        ),
                        trailing: FilledButton.tonal(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _restoreSnapshot(snap);
                          },
                          child: const Text('Restore'),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load Drive backups: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreSnapshot(DriveBackupMetadata snap) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Restore this snapshot?'),
      content: const Text('Matching entries will use the saved version. Other entries will stay in your journal.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Restore'))],
    ));
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final rows = await GoogleDriveBackupService.instance.restoreBackup(
        db,
        owner: ref.read(sessionReaderProvider).currentUserId!,
        fileId: snap.fileId,
      );
      ref.invalidate(diaryRepositoryProvider);
      ref.invalidate(mediaRepositoryProvider);
      ref.invalidate(lookupRepositoryProvider);
      ref.invalidate(sessionProvider);
      ref.invalidate(appCustomizationsProvider);
      ref.invalidate(themeModeProvider);
      ref.invalidate(vintageThemeProvider);
      ref.invalidate(notebookSettingsProvider);
      ref.invalidate(companionProfileProvider);
      ref.invalidate(gratitudeNotesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Restored $rows records from ${snap.fileName}.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = ref.watch(appCustomizationsProvider);
    final notifier = ref.read(appCustomizationsProvider.notifier);
    final googleUser = GoogleAuthService.instance.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Data & Backup')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 48),
        children: [
          _SectionTitle('Cloud Backup (Google Drive)', theme),
          if (GoogleAuthService.isSupportedPlatform && googleUser == null)
            ListTile(leading: const Icon(Icons.history), title: const Text('Find existing backups'),
              subtitle: const Text('Choose a Drive account to see your snapshots.'),
              onTap: _busy ? null : () async {
                try {
                  await GoogleAuthService.instance.signIn(scopes: GoogleAuthService.driveScopes);
                  await _loadStatus();
                } catch (error) {
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open Drive: $error')));
                }
              }),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.googleDrive,
              size: 32,
              fallbackIcon: Icons.add_to_drive_rounded,
            ),
            title: Text(
              googleUser != null
                  ? 'Google Drive (${googleUser.email})'
                  : 'Google Drive Backup',
            ),
            subtitle: Text(
              _lastBackup != null
                  ? 'Last backup: ${DiaryDateFormat.shortDate(_lastBackup!)}'
                  : 'Save a private, compressed journal snapshot to your Google Drive',
            ),
            trailing: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : FilledButton.tonal(
                    onPressed: GoogleAuthService.isSupportedPlatform ? _backupNow : null,
                    child: const Text('Backup'),
                  ),
            onTap: _loadStatus,
          ),
          ListTile(
            leading: const Icon(Icons.cloud_download_outlined),
            title: const Text('Restore from Google Drive'),
            subtitle: Text(
              _snapshots.isNotEmpty
                  ? '${_snapshots.length} cloud snapshot${_snapshots.length == 1 ? '' : 's'} available to restore'
                  : 'Sign in and restore your journal, moods, photos & profile',
            ),
            trailing: OutlinedButton(
              onPressed:
                  (!_busy && GoogleAuthService.isSupportedPlatform)
                      ? _openRestoreSheet
                      : null,
              child: const Text('Restore'),
            ),
            onTap:
                (!_busy && GoogleAuthService.isSupportedPlatform)
                    ? _openRestoreSheet
                    : null,
          ),
          ListTile(
            leading: const Icon(Icons.cloud_sync_outlined),
            title: const Text('Media Upload Policy'),
            subtitle: Text(custom.mediaSyncPolicy.label),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickMediaPolicy(context, custom, notifier),
          ),
          if (_snapshots.isNotEmpty)
            ExpansionTile(
              leading: const Icon(Icons.history_rounded),
              title: Text('Drive Snapshots (${_snapshots.length})'),
              subtitle: const Text('Restore or delete previous cloud backups'),
              children: [
                for (final snap in _snapshots)
                  ListTile(
                    dense: true,
                    title: Text(snap.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      '${DiaryDateFormat.shortDate(snap.createdAt)} · ${(snap.sizeBytes / 1024).toStringAsFixed(1)} KB',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: _busy ? null : () => _restoreSnapshot(snap),
                          child: const Text('Restore'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: _busy
                              ? null
                              : () async {
                                  await GoogleDriveBackupService.instance
                                      .deleteBackup(snap.fileId);
                                  await _loadStatus();
                                },
                        ),
                      ],
                    ),
                  ),
              ],
            ),

          const Divider(height: 28),
          _SectionTitle('Local Backup & Migration', theme),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.importExports,
              size: 28,
              fallbackIcon: Icons.import_export_rounded,
            ),
            title: const Text('Export & Smart Import'),
            subtitle: const Text('Export JSON/PDF/TXT or import StoryPad/Dear Diary files'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(RouteNames.export),
          ),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.e2eeVault,
              size: 28,
              fallbackIcon: Icons.enhanced_encryption_outlined,
            ),
            title: const Text('Zero-Knowledge E2EE Vault'),
            subtitle: const Text('12-word recovery phrase AES-256-GCM backup & restore'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(RouteNames.e2eeBackup),
          ),

          const Divider(height: 28),
          _SectionTitle('Storage', theme),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.storageManagement,
              size: 28,
              fallbackIcon: Icons.storage_rounded,
            ),
            title: const Text('Storage Management'),
            subtitle: const Text('Local media, database, cache & Google Drive quota'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(RouteNames.storageManagement),
          ),
          ListTile(
            leading: const Icon(Icons.compress_rounded),
            title: const Text('Media Compression Quality'),
            subtitle: Text(custom.compression.label),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickCompression(context, custom, notifier),
          ),
        ],
      ),
    );
  }

  void _pickMediaPolicy(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final policy in MediaSyncPolicy.values)
              ListTile(
                title: Text(policy.label),
                subtitle: Text(policy.description),
                trailing: custom.mediaSyncPolicy == policy
                    ? const Icon(Icons.check_circle, color: Colors.green)
                    : null,
                onTap: () {
                  notifier.setMediaSyncPolicy(policy);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickCompression(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final preset in AssetCompressionPreset.values)
              ListTile(
                title: Text(preset.label),
                trailing: custom.compression == preset
                    ? const Icon(Icons.check_circle, color: Colors.green)
                    : null,
                onTap: () {
                  notifier.setCompression(preset);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, this.theme);
  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

