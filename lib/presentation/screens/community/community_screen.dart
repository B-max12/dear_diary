import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../services/update/app_update_service.dart';
import '../../../services/update/website_update_coordinator.dart';
import '../../providers/customization_providers.dart';

/// Official verified external destinations ONLY (no unverified/placeholder links).
abstract final class CommunityDestinations {
  static const String supportEmail = 'awabbhammad8@gmail.com';
  static const String websiteUrl = 'https://aurlabs.online/';
  static const String productUrl = kOfficialWebsiteProductUrl;
  static const String sourceUrl = 'https://github.com/B-max12/dear_diary';

  /// Live Google Play listing URL for `com.yourname.deardiary` — intentionally
  /// null until a verified published Play listing is provided.
  static const String? verifiedPlayStoreUrl = null;

  /// Generates the EXACT public share message used identically by Copy and
  /// Android Share — strictly localized public text + official URL, with zero
  /// private diary data and zero tracking parameters.
  static String buildPublicShareMessage(String localeCode) {
    if (localeCode.toLowerCase().startsWith('ur')) {
      return 'Dear Diary — ایک پُرسکون، نجی اور آف لائن ذاتی ڈائری ایپ جہاں آپ اپنی یادیں، خیالات اور احساسات محفوظ رکھ سکتے ہیں۔\n$productUrl';
    }
    return 'Dear Diary — a private, offline-first personal sanctuary for your daily memories, moods, and reflections.\n$productUrl';
  }
}

/// `More → Community` screen (Section 09) + Website Channel Update Checker (Section 10).
class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({
    super.key,
    this.updateService,
    this.apkInstaller,
  });

  final AppUpdateService? updateService;
  final WebsiteApkInstaller? apkInstaller;

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  static const int _currentVersionCode = AppConstants.appVersionCode;
  static const String _currentVersionName = AppConstants.appVersionName;

  late final AppUpdateService _updater =
      widget.updateService ?? AppUpdateService();
  late final WebsiteApkInstaller _installer =
      widget.apkInstaller ?? const PlatformWebsiteApkInstaller();
  bool _checkingUpdate = false;
  bool _downloadingApk = false;
  bool _installingApk = false;
  bool _cancelRequested = false;
  double? _downloadProgress;
  AppReleaseMetadata? _availableRelease;
  String? _verifiedApkPath;
  String? _updateMessage;

  Future<void> _openVerifiedUri(Uri uri, {required String fallbackLabel}) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        _showUnavailableFallback(uri.toString(), fallbackLabel);
      }
    } catch (_) {
      if (mounted) {
        _showUnavailableFallback(uri.toString(), fallbackLabel);
      }
    }
  }

  void _showUnavailableFallback(String dest, String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('No app available to open $label.'),
        action: SnackBarAction(
          label: 'Copy',
          onPressed: () => Clipboard.setData(ClipboardData(text: dest)),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showShareSheet(String localeCode) async {
    final shareText = CommunityDestinations.buildPublicShareMessage(localeCode);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Share Dear Diary',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Public preview only — contains zero private diary entries or tracking.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Container(
                key: const Key('share_preview_box'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Theme.of(ctx)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.55),
                  border: Border.all(
                    color: Theme.of(ctx)
                        .colorScheme
                        .outlineVariant
                        .withValues(alpha: 0.6),
                  ),
                ),
                child: SelectableText(
                  shareText,
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(height: 1.45),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('share_copy_button'),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copy'),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: shareText));
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                        }
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied public share text.'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('share_android_button'),
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Share'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        try {
                          await SharePlus.instance.share(
                            ShareParams(text: shareText),
                          );
                        } catch (_) {
                          await Clipboard.setData(ClipboardData(text: shareText));
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Share sheet unavailable — copied text instead.',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRateUsSheet() async {
    var stars = 0;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final hasStore = CommunityDestinations.verifiedPlayStoreUrl != null;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Rate Dear Diary',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasStore
                        ? 'Tap a star to rate us on Google Play.'
                        : 'Tap a star to share your feedback directly with the Dear Diary team.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 1; i <= 5; i++)
                        IconButton(
                          key: ValueKey('rate_star_$i'),
                          iconSize: 34,
                          icon: Icon(
                            i <= stars
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: i <= stars ? const Color(0xFFF59E0B) : null,
                          ),
                          onPressed: () => setSheetState(() => stars = i),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Not now'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          key: const Key('rate_submit_button'),
                          onPressed: stars == 0
                              ? null
                              : () {
                                  Navigator.of(ctx).pop();
                                  if (hasStore) {
                                    _openVerifiedUri(
                                      Uri.parse(
                                        CommunityDestinations.verifiedPlayStoreUrl!,
                                      ),
                                      fallbackLabel: 'store listing',
                                    );
                                  } else {
                                    _openVerifiedUri(
                                      Uri.parse(
                                        'mailto:${CommunityDestinations.supportEmail}?subject=${Uri.encodeComponent("Dear Diary Feedback ($stars/5 stars)")}',
                                      ),
                                      fallbackLabel: 'feedback email',
                                    );
                                  }
                                },
                          child: Text(hasStore ? 'Open Store' : 'Send Feedback'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showPrivacySummary() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Privacy & Data Commitment'),
        content: const Text(
          'Dear Diary is offline-first and private by design:\n\n'
          '• Entries, photos, audio, and locks stay locally on your device.\n'
          '• Google Drive Backup is strictly opt-in and writes only to your private appDataFolder.\n'
          '• AI companion requests are sent only when you explicitly message Safina with your own configured provider.\n'
          '• Diagnostics are never sent automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _checkForUpdates() async {
    setState(() {
      _checkingUpdate = true;
      _updateMessage = null;
      _availableRelease = null;
      _verifiedApkPath = null;
    });
    final installedInfo = await _installer.getInstalledAppInfo();
    final installedCert = (installedInfo != null &&
            installedInfo.signingCertSha256.isNotEmpty)
        ? installedInfo.signingCertSha256
        : await _installer.getInstalledSigningCertSha256();
    final effectiveCode =
        (installedInfo != null && installedInfo.versionCode > 0)
            ? installedInfo.versionCode
            : _currentVersionCode;
    final res = await _updater.checkForUpdates(
      currentVersionCode: effectiveCode,
      deviceAndroidSdk:
          (installedInfo != null && installedInfo.sdkInt > 0)
              ? installedInfo.sdkInt
              : null,
      installedSigningCertSha256: installedCert,
      installedAbi: installedInfo?.installedAbi,
      supportedAbis: installedInfo?.supportedAbis ?? const <String>[],
      installedPackageId:
          (installedInfo != null && installedInfo.packageId.isNotEmpty)
              ? installedInfo.packageId
              : null,
    );
    if (!mounted) return;
    setState(() {
      _checkingUpdate = false;
      if (res.error != null) {
        _updateMessage = res.error;
      } else if (res.updateAvailable && res.release != null) {
        _availableRelease = res.release;
        _updateMessage =
            'Version ${res.release!.versionName} (${res.release!.selectedAbi}) available (${(res.release!.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB).';
      } else {
        final labelVer =
            (installedInfo != null && installedInfo.versionName.isNotEmpty)
                ? installedInfo.versionName
                : _currentVersionName;
        _updateMessage = 'You are up to date (v$labelVer).';
      }
    });
  }

  Future<void> _downloadVerifiedApk() async {
    final rel = _availableRelease;
    if (rel == null || _downloadingApk) return;
    setState(() {
      _downloadingApk = true;
      _cancelRequested = false;
      _downloadProgress = 0.0;
      _verifiedApkPath = null;
      _updateMessage = 'Downloading & verifying integrity…';
    });
    try {
      final cacheDir = await _installer.getUpdateCacheDirectory();
      final file = await _updater.downloadAndVerifyApk(
        release: rel,
        targetDir: cacheDir,
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
        isCancelled: () => _cancelRequested,
      );
      if (!mounted) return;
      setState(() {
        _downloadingApk = false;
        _verifiedApkPath = file.path;
        _updateMessage =
            'Ready to install v${rel.versionName} (${rel.selectedAbi}, SHA-256 verified).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloadingApk = false;
        _downloadProgress = null;
        _updateMessage = e.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  Future<void> _confirmAndInstallApk() async {
    final path = _verifiedApkPath;
    final release = _availableRelease;
    if (path == null || release == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Install Verified Update?'),
        content: Text(
          'Android will ask for your explicit confirmation before installing Dear Diary v${release.versionName} (${release.selectedAbi}).\n\nYour diary entries, encryption keys, media, and settings will be preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue to Installer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _installingApk = true;
      _updateMessage = 'Verifying package & opening Android installer…';
    });
    final outcome = await _installer.requestExplicitInstall(
      verifiedApk: File(path),
      metadata: release,
    );
    if (!mounted) return;
    setState(() {
      _installingApk = false;
      switch (outcome) {
        case ApkInstallOutcome.launchedConfirmation:
          _updateMessage = 'Android installer opened for your confirmation.';
        case ApkInstallOutcome.permissionDenied:
          _updateMessage =
              'Enable "Allow from this source" for Dear Diary in Android settings, then return and tap Ready to install again.';
        case ApkInstallOutcome.signatureMismatch:
          _verifiedApkPath = null;
          _updateMessage =
              'Install blocked: APK signing certificate does not match this installation.';
        case ApkInstallOutcome.packageMismatch:
          _verifiedApkPath = null;
          _updateMessage =
              'Install blocked: APK package ID does not match Dear Diary.';
        case ApkInstallOutcome.downgradeBlocked:
          _verifiedApkPath = null;
          _updateMessage =
              'Install blocked: APK versionCode is not newer than this installation.';
        case ApkInstallOutcome.abiMismatch:
          _verifiedApkPath = null;
          _updateMessage =
              'Install blocked: APK architecture is incompatible with this device.';
        case ApkInstallOutcome.invalidApk:
          _verifiedApkPath = null;
          _updateMessage =
              'Install blocked: downloaded APK file is invalid or corrupted.';
        case ApkInstallOutcome.launchFailed:
          final detail = _installer.lastInstallError;
          _updateMessage = (detail != null && detail.isNotEmpty)
              ? 'Could not open Android installer: $detail'
              : 'Could not open Android installer. Check "Install unknown apps" permission and try again.';
        case ApkInstallOutcome.cancelled:
          _updateMessage = 'Installation cancelled.';
        case ApkInstallOutcome.unsupportedPlatform:
          _updateMessage =
              'APK verified at $path (install on an Android device).';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = ref.watch(appCustomizationsProvider);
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
          'Community',
          style: useSanctuary
              ? TextStyle(
                  fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                  fontWeight: FontWeight.w700,
                )
              : null,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
        children: [
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  key: const Key('community_share_tile'),
                  leading: const Icon(Icons.share_outlined),
                  title: const Text('Share Dear Diary'),
                  subtitle: const Text('Preview & share official public link'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showShareSheet(custom.localeCode),
                ),
                const Divider(height: 1),
                ListTile(
                  key: const Key('community_rate_tile'),
                  leading: const Icon(Icons.star_outline_rounded),
                  title: const Text('Rate Us'),
                  subtitle: Text(
                    CommunityDestinations.verifiedPlayStoreUrl != null
                        ? 'Rate Dear Diary on Google Play'
                        : 'Share a rating & feedback with the team',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showRateUsSheet,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined),
                  title: const Text('Feedback & Bug Reports'),
                  subtitle: const Text(CommunityDestinations.supportEmail),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openVerifiedUri(
                    Uri.parse(
                      'mailto:${CommunityDestinations.supportEmail}?subject=Dear%20Diary%20Feedback%20%2F%20Bug%20Report',
                    ),
                    fallbackLabel: 'email client',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.volunteer_activism_outlined),
                  title: const Text('Support Us & Website'),
                  subtitle: const Text(CommunityDestinations.websiteUrl),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openVerifiedUri(
                    Uri.parse(CommunityDestinations.websiteUrl),
                    fallbackLabel: 'website',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.code_rounded),
                  title: const Text('Source Code & Releases'),
                  subtitle: const Text('github.com/B-max12/dear_diary'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openVerifiedUri(
                    Uri.parse(CommunityDestinations.sourceUrl),
                    fallbackLabel: 'GitHub repository',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Commitment'),
                  subtitle: const Text('Local-first storage & zero telemetry'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showPrivacySummary,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Open-Source Licenses'),
                  subtitle: const Text('View bundled local third-party licenses'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Dear Diary',
                    applicationVersion: _currentVersionName,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.replay_rounded),
                  title: const Text('Replay Welcome & Setup'),
                  subtitle: const Text('Revisit onboarding safely without erasing entries'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(RouteNames.onboarding),
                ),
              ],
            ),
          ),

          // Manual Website Build Updater (hidden on Play Store builds)
          if (_updater.isWebsiteChannel) ...[
            const SizedBox(height: 14),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.system_update_outlined),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Website Build Updates',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Installed v$_currentVersionName · ${CommunityDestinations.productUrl}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_updateMessage != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _updateMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (_availableRelease != null &&
                        _availableRelease!.changelog.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        _availableRelease!.changelog,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    if (_downloadingApk) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(value: _downloadProgress),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonal(
                          key: const Key('check_updates_button'),
                          onPressed:
                              (_checkingUpdate || _downloadingApk) ? null : _checkForUpdates,
                          child: Text(
                            _checkingUpdate ? 'Checking…' : 'Check for Updates',
                          ),
                        ),
                        if (_availableRelease != null &&
                            _verifiedApkPath == null &&
                            !_downloadingApk)
                          FilledButton(
                            onPressed: _downloadVerifiedApk,
                            child: const Text('Download Update'),
                          ),
                        if (_downloadingApk)
                          OutlinedButton(
                            onPressed: () => setState(() => _cancelRequested = true),
                            child: const Text('Cancel'),
                          ),
                        if (_verifiedApkPath != null)
                          FilledButton.icon(
                            onPressed: _installingApk ? null : _confirmAndInstallApk,
                            icon: _installingApk
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.install_mobile_rounded, size: 18),
                            label: Text(
                              _installingApk ? 'Opening installer…' : 'Ready to install',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
