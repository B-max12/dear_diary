import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../services/google/drive_backup_state.dart';
import '../../../services/update/website_update_coordinator.dart';
import '../../providers/customization_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/user_avatar.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final langOption = AppLocalizations.optionFor(custom.localeCode);
    final driveState = ref.watch(driveBackupCoordinatorProvider);
    final updateState = ref.watch(websiteUpdateProvider);
    final updateNotifier = ref.read(websiteUpdateProvider.notifier);
    final theme = Theme.of(context);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    String backupRowSubtitle() {
      return switch (driveState.phase) {
        DriveBackupPhase.syncing => 'Syncing…',
        DriveBackupPhase.waiting => 'Waiting to back up…',
        DriveBackupPhase.upToDate when driveState.isUpToDate =>
          'Up to date · ${DiaryDateFormat.shortDate(driveState.lastVerifiedBackupAt!.toLocal())}, ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(driveState.lastVerifiedBackupAt!.toLocal()))}',
        DriveBackupPhase.pendingChanges || DriveBackupPhase.upToDate =>
          driveState.hasPendingChanges
              ? '${driveState.pendingChangesCount} pending local change(s)'
              : 'Saved locally · Tap to back up',
        DriveBackupPhase.error =>
          driveState.errorMessage ?? 'Backup failed · Tap to retry',
        DriveBackupPhase.disconnected =>
          'Saved locally · Connect Google Drive or Local Vault',
      };
    }

    Widget backupRowTrailing() {
      if (driveState.phase == DriveBackupPhase.syncing) {
        return const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      }
      if (driveState.isUpToDate) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: 'Backup up to date',
              child: const Icon(
                Icons.check_circle_rounded,
                key: Key('settings_drive_check'),
                color: Color(0xFF16A34A),
                size: 20,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded),
          ],
        );
      }
      if (driveState.phase == DriveBackupPhase.error) {
        return const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 20),
            SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded),
          ],
        );
      }
      return const Icon(Icons.chevron_right_rounded);
    }

    return Scaffold(
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: AppBar(
        backgroundColor: useSanctuary ? tokens.surface : null,
        foregroundColor: useSanctuary ? tokens.textPrimary : null,
        leading: const AppBackButton(fallbackRoute: RouteNames.more),
        title: Text(AppLocalizations.tr(custom.localeCode, 'settings')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
          children: [
            // ── 1. My journal (Top of page) ──────────────────────
            Text('My journal', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: session.when(
                  data: (user) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          UserAvatar(
                            user: user,
                            radius: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.displayName ?? 'My journal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Stored on this device',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push(RouteNames.profile),
                            icon: const Icon(Icons.badge_outlined, size: 18),
                            label: const Text('Profile'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  loading: () => const Text('Loading…'),
                  error: (_, __) => const Text('My journal'),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ── 2. General & Appearance (Consolidated under Customizations) ──
            Text(
              AppLocalizations.tr(custom.localeCode, 'general'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading: const AnimatedGifIcon(
                      AppGifIcons.customizations,
                      size: 30,
                      circular: true,
                      padding: 2,
                      fallbackIcon: Icons.palette_outlined,
                    ),
                    title: Text(
                      AppLocalizations.tr(custom.localeCode, 'customizations'),
                    ),
                    subtitle: const Text(
                      'Theme, color seed, app icon, fonts, day colors, shortcuts',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(RouteNames.customizations),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    key: const Key('settings_data_backup_row'),
                    leading: const AnimatedGifIcon(
                      AppGifIcons.dataBackup,
                      size: 30,
                      circular: true,
                      padding: 2,
                      fallbackIcon: Icons.cloud_done_outlined,
                    ),
                    title: Text(
                      AppLocalizations.tr(custom.localeCode, 'data_backup'),
                    ),
                    subtitle: Text(
                      backupRowSubtitle(),
                      key: const Key('settings_data_backup_status'),
                    ),
                    trailing: backupRowTrailing(),
                    onTap: () => context.push(RouteNames.dataBackup),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const AnimatedGifIcon(
                      AppGifIcons.storageManagement,
                      size: 30,
                      circular: true,
                      padding: 2,
                      fallbackIcon: Icons.sd_storage_outlined,
                    ),
                    title: Text(
                      AppLocalizations.tr(
                        custom.localeCode,
                        'storage_management',
                      ),
                    ),
                    subtitle: const Text(
                      'Local media, cache & Google Drive quota',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(RouteNames.storageManagement),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const AnimatedGifIcon(
                      AppGifIcons.language,
                      size: 30,
                      circular: true,
                      padding: 2,
                      fallbackIcon: Icons.translate_rounded,
                    ),
                    title: Text(
                      AppLocalizations.tr(custom.localeCode, 'language'),
                    ),
                    subtitle: Text(
                      '${langOption.nativeName} (${langOption.englishName})',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(RouteNames.languagePicker),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const AnimatedGifIcon(
                      AppGifIcons.reminder,
                      size: 30,
                      circular: true,
                      padding: 2,
                      fallbackIcon: Icons.notifications_active_outlined,
                    ),
                    title: Text(
                      AppLocalizations.tr(custom.localeCode, 'reminders'),
                    ),
                    subtitle: const Text(
                      'Daily writing, On This Day & Gratitude Jar',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(RouteNames.reminders),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ── 4. Journal ────────────────────────────────────────
            Text('Journal', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const AnimatedGifIcon(
                  AppGifIcons.categoriesMood,
                  size: 30,
                  circular: true,
                  padding: 2,
                  fallbackIcon: Icons.category_outlined,
                ),
                title: const Text('Categories & Moods'),
                subtitle: const Text('Manage your custom categories and moods'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(RouteNames.categories),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const AnimatedGifIcon(
                  AppGifIcons.safina,
                  size: 30,
                  circular: true,
                  padding: 2,
                  fallbackIcon: Icons.auto_awesome_outlined,
                ),
                title: const Text('AI Assistant'),
                subtitle: const Text('Configure your AI provider & API keys'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(RouteNames.aiSettings),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const AnimatedGifIcon(
                  AppGifIcons.recentlyDeleted,
                  size: 30,
                  circular: true,
                  padding: 2,
                  fallbackIcon: Icons.delete_outline,
                ),
                title: const Text('Recently Deleted'),
                subtitle: const Text('Restore or permanently delete entries'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(RouteNames.trash),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const AnimatedGifIcon(
                  AppGifIcons.importExports,
                  size: 30,
                  circular: true,
                  padding: 2,
                  fallbackIcon: Icons.file_download_outlined,
                ),
                title: const Text('Export Diary'),
                subtitle: const Text('PDF, Markdown, TXT, JSON'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(RouteNames.export),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const AnimatedGifIcon(
                  AppGifIcons.securityPrivacy,
                  size: 30,
                  circular: true,
                  padding: 2,
                  fallbackIcon: Icons.lock_outline,
                ),
                title: const Text('Security & Privacy'),
                subtitle: const Text('App Lock PIN and privacy settings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(RouteNames.securitySettings),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const AnimatedGifIcon(
                  AppGifIcons.featureGuide,
                  size: 30,
                  circular: true,
                  padding: 2,
                  fallbackIcon: Icons.help_outline_rounded,
                ),
                title: const Text('Features Guide'),
                subtitle: const Text(
                  'Detailed guide to all icons, features, and tools',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(RouteNames.featuresGuide),
              ),
            ),

            const SizedBox(height: 28),

            // ── 5. About Developer & Support ─────────────────────
            Text(
              'About Developer & Support',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const AnimatedGifIcon(
                          AppGifIcons.aboutDeveloper,
                          size: 40,
                          circular: true,
                          padding: 4,
                          fallbackIcon: Icons.code_rounded,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Aur Labs and Solutions',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Founder: Awab Ur Rehman',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Crafted with privacy, heart and care',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Text(
                      'Supporting Email & Bug Reporting:',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final uri = Uri.parse(
                          'mailto:awabbhammad8@gmail.com?subject=Dear%20Diary%20Support%20%2F%20Bug%20Report',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.email_outlined,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'awabbhammad8@gmail.com',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                decoration: TextDecoration.underline,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () async {
                          final uri = Uri.parse('https://aurlabs.online/');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        },
                        icon: const Icon(Icons.language_rounded, size: 18),
                        label: const Text(
                          'Download More Software from AUR LABs',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: theme.dividerColor.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.bug_report_outlined,
                            size: 18,
                            color: theme.colorScheme.secondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Agar aap ko koi bug ya masla nazar aaye to us ki report karein. Mumkin ho to maslay ka screenshot attach karke email ke zariye bhejein.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'If you find Dear Diary meaningful, consider supporting future development and maintenance.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ── Settings → About → Updates (Section 10 Policy) ───
            Card(
              key: const Key('settings_about_updates_card'),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.system_update_rounded,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'About · Updates',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (!updateState.isWebsiteChannel)
                      Text(
                        'Updates for this store installation are delivered through Google Play. Website update checks are disabled.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    else ...[
                      Text(
                        'Checks public release metadata on aurlabs.online at most once every 24 hours when online. No account token, journal text, device ID, or analytics are sent, and APK downloads never start without your tap.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        key: const Key('settings_auto_update_switch'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Automatic Daily Update Checks'),
                        subtitle: Text(
                          updateState.isDebugBuild
                              ? 'Disabled automatically in debug builds'
                              : (updateState.autoCheckEnabled
                                  ? 'Checks once per 24h when connected'
                                  : 'Off — manual check remains available'),
                        ),
                        value: updateState.autoCheckEnabled,
                        onChanged: updateState.isAutoPolicySupported
                            ? (v) => updateNotifier.setAutoCheckEnabled(v)
                            : null,
                      ),
                      if (updateState.lastSuccessfulCheckAtUtc != null)
                        Text(
                          'Last verified check: ${DiaryDateFormat.shortDate(updateState.lastSuccessfulCheckAtUtc!.toLocal())}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (updateState.lastAttemptAtUtc != null)
                        Text(
                          'Last check attempt: ${DiaryDateFormat.shortDate(updateState.lastAttemptAtUtc!.toLocal())}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (updateState.statusMessage != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          updateState.statusMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (updateState.errorMessage != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          updateState.errorMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      if (updateState.isDownloading) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: updateState.downloadProgress),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            key: const Key('settings_manual_update_button'),
                            icon: updateState.isChecking
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 18),
                            label: Text(
                              updateState.isChecking
                                  ? 'Checking…'
                                  : 'Check for Updates',
                            ),
                            onPressed: updateState.isChecking
                                ? null
                                : () => updateNotifier.checkManually(),
                          ),
                          if (updateState.availableRelease != null &&
                              !updateState.isDownloading &&
                              updateState.verifiedApkPath == null)
                            FilledButton.icon(
                              icon: const Icon(Icons.download_rounded, size: 18),
                              label: Text(
                                updateState.availableRelease!.sizeBytes > 0
                                    ? 'Download v${updateState.availableRelease!.versionName} (${(updateState.availableRelease!.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB)'
                                    : 'Download v${updateState.availableRelease!.versionName}',
                              ),
                              onPressed: () =>
                                  updateNotifier.downloadAvailableRelease(),
                            ),
                          if (updateState.isDownloading)
                            OutlinedButton(
                              onPressed: updateNotifier.cancelDownload,
                              child: const Text('Cancel'),
                            ),
                          if (updateState.verifiedApkPath != null)
                            FilledButton.icon(
                              key: const Key('settings_ready_to_install_button'),
                              icon: updateState.isInstalling
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.verified_rounded, size: 18),
                              label: Text(
                                updateState.isInstalling
                                    ? 'Opening installer…'
                                    : 'Ready to install',
                              ),
                              onPressed: updateState.isInstalling
                                  ? null
                                  : () => updateNotifier.launchVerifiedInstall(),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
