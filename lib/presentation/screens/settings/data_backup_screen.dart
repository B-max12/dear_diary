import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../../services/google/drive_backup_state.dart';
import '../../../services/google/google_auth_service.dart';
import '../../../services/google/google_drive_backup_service.dart';
import '../../../services/reminders/reminder_service.dart';
import '../../../services/study_buddy/bunbun_rig.dart';
import '../../../services/study_buddy/study_buddy_controller.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_providers.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/favorite_entries_provider.dart';
import '../../providers/gratitude_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../providers/media_providers.dart';
import '../../providers/notebook_providers.dart';
import '../../providers/session_provider.dart';
import '../../providers/theme_providers.dart';

/// `Settings → Data & Backup` hub (Section 08):
/// - Per-account Google Drive backup state machine (separate from two-way sync)
/// - Consistent row + detail status: waiting, Syncing…, green check + localized time
/// - Mid-upload edit retention, failure retry preserving previous verified timestamp
/// - Optional batched Auto Backup stopping immediately on opt-out or disconnect
/// - Account-switch explicit consent guard when pending changes exist
/// - Local Encrypted Vault, Export/Import, Storage Management, Media Compression
class DataBackupScreen extends ConsumerStatefulWidget {
  const DataBackupScreen({super.key});

  @override
  ConsumerState<DataBackupScreen> createState() => _DataBackupScreenState();
}

class _DataBackupScreenState extends ConsumerState<DataBackupScreen> {
  bool _loadingSnapshots = false;
  List<DriveBackupMetadata> _snapshots = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadStatus);
  }

  Future<void> _loadStatus() async {
    final user = GoogleAuthService.instance.currentUser;
    if (user != null) {
      await ref.read(driveBackupCoordinatorProvider.notifier).connectAccount(
            user.email,
          );
    }
    List<DriveBackupMetadata> list = const [];
    if (GoogleAuthService.instance.isSignedIn) {
      try {
        if (mounted) setState(() => _loadingSnapshots = true);
        list = await GoogleDriveBackupService.instance.listBackups();
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _loadingSnapshots = false;
        _snapshots = list;
      });
    }
  }

  Future<void> _connectAccount() async {
    if (!GoogleAuthService.isSupportedPlatform) return;
    try {
      final account = await GoogleAuthService.instance.signIn(
        scopes: GoogleAuthService.driveScopes,
      );
      if (account == null || !mounted) return;
      final connected = await ref
          .read(driveBackupCoordinatorProvider.notifier)
          .connectAccount(account.email);
      if (!connected && mounted) {
        await _promptAccountSwitchConsent(account.email);
        return;
      }
      await _loadStatus();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not connect Google Drive: $error')),
        );
      }
    }
  }

  Future<void> _promptAccountSwitchConsent(String newEmail) async {
    final driveState = ref.read(driveBackupCoordinatorProvider);
    final consent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Switch Google Drive Account?'),
        content: Text(
          'You have ${driveState.pendingChangesCount} local change(s) not yet backed up to ${driveState.connectedEmail ?? 'your previous account'}.\n\n'
          'Do you want to switch backup destination to $newEmail? Pending edits will never upload to another account without your consent.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Current Account'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Switch & Allow'),
          ),
        ],
      ),
    );
    if (consent == true && mounted) {
      await ref.read(driveBackupCoordinatorProvider.notifier).connectAccount(
            newEmail,
            consentToTransferPending: true,
          );
      await _loadStatus();
    }
  }

  Future<void> _disconnectAccount() async {
    await ref.read(driveBackupCoordinatorProvider.notifier).disconnectAccount();
    try {
      await GoogleAuthService.instance.signOut();
    } catch (_) {}
    if (mounted) {
      setState(() => _snapshots = const []);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Disconnected Google Drive. Automatic backups stopped; your local diary remains safe.',
          ),
        ),
      );
    }
  }

  Future<void> _backupNow() async {
    final coordinator = ref.read(driveBackupCoordinatorProvider.notifier);
    var driveState = ref.read(driveBackupCoordinatorProvider);

    if (!driveState.isConnected) {
      await _connectAccount();
      driveState = ref.read(driveBackupCoordinatorProvider);
      if (!driveState.isConnected) return;
    }

    final custom = ref.read(appCustomizationsProvider);
    final includeMedia = custom.mediaSyncPolicy != MediaSyncPolicy.textOnly;

    final ok = await coordinator.runBackup(() async {
      if (custom.mediaSyncPolicy == MediaSyncPolicy.wifiOnly && includeMedia) {
        final connection = await Connectivity().checkConnectivity();
        if (!connection.contains(ConnectivityResult.wifi) &&
            !connection.contains(ConnectivityResult.ethernet)) {
          throw StateError(
            'Offline or mobile data — connect to Wi-Fi or choose Wi-Fi & Mobile Data.',
          );
        }
      }
      final db = ref.read(appDatabaseProvider);
      final meta = await GoogleDriveBackupService.instance.createBackup(
        db,
        owner: ref.read(sessionReaderProvider).currentUserId!,
        includeMedia: includeMedia,
      );
      return meta.createdAt;
    });

    if (ok) {
      await _loadStatus();
      if (mounted) {
        final updated = ref.read(driveBackupCoordinatorProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              updated.hasPendingChanges
                  ? 'Snapshot backed up. ${updated.pendingChangesCount} newer edit(s) pending.'
                  : 'Backup verified on Google Drive.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _openRestoreSheet() async {
    if (!GoogleAuthService.isSupportedPlatform) return;
    setState(() => _loadingSnapshots = true);
    try {
      if (!GoogleAuthService.instance.isSignedIn) {
        final account = await GoogleAuthService.instance.signIn(
          scopes: GoogleAuthService.driveScopes,
        );
        if (account != null) {
          await ref
              .read(driveBackupCoordinatorProvider.notifier)
              .connectAccount(account.email);
        }
      }
      final list = await GoogleDriveBackupService.instance.listBackups();
      if (!mounted) return;
      setState(() => _snapshots = list);
      if (list.isEmpty) {
        final email =
            GoogleAuthService.instance.currentUser?.email ?? 'this account';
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
      if (mounted) setState(() => _loadingSnapshots = false);
    }
  }

  Future<void> _restoreSnapshot(DriveBackupMetadata snap) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this snapshot?'),
        content: const Text(
          'Matching entries will use the saved version. Other local entries remain in your journal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _loadingSnapshots = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final rows = await GoogleDriveBackupService.instance.restoreBackup(
        db,
        owner: ref.read(sessionReaderProvider).currentUserId!,
        fileId: snap.fileId,
      );
      ref.invalidate(diaryRepositoryProvider);
      ref.invalidate(allEntriesProvider);
      ref.invalidate(todayEntriesProvider);
      ref.invalidate(mediaRepositoryProvider);
      ref.invalidate(lookupRepositoryProvider);
      ref.invalidate(sessionProvider);
      ref.invalidate(appCustomizationsProvider);
      ref.invalidate(myWorldConfigProvider);
      ref.invalidate(sanctuaryAtmosphereProvider);
      ref.invalidate(favoriteEntriesProvider);
      ref.invalidate(themeModeProvider);
      ref.invalidate(vintageThemeProvider);
      ref.invalidate(notebookSettingsProvider);
      ref.invalidate(companionProfileProvider);
      ref.invalidate(gratitudeJarsProvider);
      ref.invalidate(gratitudeNotesProvider);
      ref.invalidate(bunBunRoomPreferenceProvider);
      ref.invalidate(bunBunSoundEnabledProvider);
      ref.invalidate(studyBuddyProvider);
      await ReminderService.instance.rescheduleAllActiveReminders();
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
      if (mounted) setState(() => _loadingSnapshots = false);
    }
  }

  String _formatLocalizedTimestamp(BuildContext context, DateTime dt) {
    final local = dt.toLocal();
    final timeStr = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(local));
    return '${DiaryDateFormat.shortDate(local)}, $timeStr';
  }

  String _statusHeadline(BuildContext context, DriveBackupState s) {
    return switch (s.phase) {
      DriveBackupPhase.disconnected => 'Not connected to Google Drive',
      DriveBackupPhase.waiting => s.pendingAccountSwitchEmail != null
          ? 'Waiting for account switch confirmation'
          : 'Waiting to back up',
      DriveBackupPhase.syncing => 'Syncing…',
      DriveBackupPhase.upToDate when s.isUpToDate =>
        'Backed up · ${_formatLocalizedTimestamp(context, s.lastVerifiedBackupAt!)}',
      DriveBackupPhase.upToDate || DriveBackupPhase.pendingChanges =>
        s.hasPendingChanges
            ? '${s.pendingChangesCount} pending change${s.pendingChangesCount == 1 ? '' : 's'} saved locally'
            : 'Saved locally · Ready to back up',
      DriveBackupPhase.error => s.errorMessage ?? 'Backup failed — tap Retry',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = ref.watch(appCustomizationsProvider);
    final notifier = ref.read(appCustomizationsProvider.notifier);
    final driveState = ref.watch(driveBackupCoordinatorProvider);
    final coordinator = ref.read(driveBackupCoordinatorProvider.notifier);
    final isSyncing =
        driveState.phase == DriveBackupPhase.syncing || _loadingSnapshots;

    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    return Scaffold(
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: AppBar(
        backgroundColor: useSanctuary ? tokens.surface : null,
        foregroundColor: useSanctuary ? tokens.textPrimary : null,
        leading: const AppBackButton(fallbackRoute: RouteNames.more),
        title: Text(
          'Data & Backup',
          style: useSanctuary
              ? TextStyle(
                  fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                  fontWeight: FontWeight.w700,
                )
              : null,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 96),
        children: [
          _SectionTitle('Cloud Backup (Google Drive)', theme),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Card(
              key: const Key('drive_status_card'),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        if (driveState.isUpToDate)
                          Semantics(
                            label: 'Google Drive backup up to date',
                            child: const Icon(
                              Icons.check_circle_rounded,
                              key: Key('drive_up_to_date_check'),
                              color: Color(0xFF16A34A),
                              size: 26,
                            ),
                          )
                        else if (driveState.phase == DriveBackupPhase.syncing)
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        else if (driveState.phase == DriveBackupPhase.error)
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Color(0xFFDC2626),
                            size: 26,
                          )
                        else
                          const AnimatedGifIcon(
                            AppGifIcons.googleDrive,
                            size: 28,
                            fallbackIcon: Icons.add_to_drive_rounded,
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                driveState.isConnected
                                    ? driveState.connectedEmail!
                                    : 'Google Drive Backup',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _statusHeadline(context, driveState),
                                key: const Key('drive_status_headline'),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: driveState.phase ==
                                          DriveBackupPhase.error
                                      ? const Color(0xFFDC2626)
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Local journal: Saved on this device · Backup only (separate from two-way sync)'
                      '${driveState.lastVerifiedBackupAt != null ? '\nLast verified backup: ${_formatLocalizedTimestamp(context, driveState.lastVerifiedBackupAt!)}' : ''}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                    if (driveState.phase == DriveBackupPhase.syncing) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(value: driveState.progress),
                    ],
                    if (driveState.pendingAccountSwitchEmail != null) ...[
                      const SizedBox(height: 10),
                      FilledButton.tonal(
                        onPressed: () => _promptAccountSwitchConsent(
                          driveState.pendingAccountSwitchEmail!,
                        ),
                        child: Text(
                          'Review switch to ${driveState.pendingAccountSwitchEmail}',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (!driveState.isConnected)
                          FilledButton.tonalIcon(
                            key: const Key('drive_connect_button'),
                            onPressed: (!isSyncing &&
                                    GoogleAuthService.isSupportedPlatform)
                                ? _connectAccount
                                : null,
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: const Text('Connect'),
                          )
                        else ...[
                          FilledButton.icon(
                            key: const Key('drive_backup_now_button'),
                            onPressed: (!isSyncing &&
                                    GoogleAuthService.isSupportedPlatform)
                                ? _backupNow
                                : null,
                            icon: Icon(
                              driveState.phase == DriveBackupPhase.error
                                  ? Icons.refresh_rounded
                                  : Icons.cloud_upload_outlined,
                              size: 18,
                            ),
                            label: Text(
                              driveState.phase == DriveBackupPhase.error
                                  ? 'Retry'
                                  : 'Back up now',
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const Key('drive_restore_button'),
                            onPressed: (!isSyncing &&
                                    GoogleAuthService.isSupportedPlatform)
                                ? _openRestoreSheet
                                : null,
                            icon: const Icon(
                              Icons.cloud_download_outlined,
                              size: 18,
                            ),
                            label: const Text('Restore'),
                          ),
                          TextButton(
                            key: const Key('drive_disconnect_button'),
                            onPressed: isSyncing ? null : _disconnectAccount,
                            child: const Text('Disconnect'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          SwitchListTile(
            key: const Key('drive_auto_backup_switch'),
            secondary: const Icon(Icons.schedule_send_outlined),
            title: const Text('Automatic Backup'),
            subtitle: const Text(
              'Saves locally first, batches rapid edits, and stops immediately if disabled or disconnected',
            ),
            value: driveState.autoBackupEnabled,
            onChanged: driveState.isConnected
                ? (v) => coordinator.setAutoBackupEnabled(v)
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
                    title: Text(
                      snap.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${DiaryDateFormat.shortDate(snap.createdAt)} · ${(snap.sizeBytes / 1024).toStringAsFixed(1)} KB',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed:
                              isSyncing ? null : () => _restoreSnapshot(snap),
                          child: const Text('Restore'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: isSyncing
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
            subtitle: const Text(
              'Export JSON/PDF/TXT or import StoryPad/Dear Diary files',
            ),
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
            subtitle: const Text(
              'Encrypted local export/import with preview, integrity check & rollback',
            ),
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
            subtitle: const Text(
              'Local media, database, cache & Google Drive quota',
            ),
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
