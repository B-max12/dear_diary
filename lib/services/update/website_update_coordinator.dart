import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import 'app_update_service.dart';

/// Minimum 24-hour interval between automatic website update checks (Section 10).
const Duration kWebsiteUpdateMinInterval = Duration(hours: 24);
const String kWebsiteUpdateUniqueTaskId = 'dear_diary_website_daily_update_check';

/// Outcome returned when handing a verified APK to the explicit Android installer.
enum ApkInstallOutcome {
  launchedConfirmation,
  permissionDenied,
  signatureMismatch,
  packageMismatch,
  downgradeBlocked,
  abiMismatch,
  invalidApk,
  launchFailed,
  cancelled,
  unsupportedPlatform,
}

/// Interface for the unique, network-constrained 24-hour background task.
abstract class WebsiteUpdateScheduler {
  Future<void> scheduleUniqueNetworkConstrained({
    required String uniqueTaskId,
    required Duration minInterval,
  });

  Future<void> cancelUnique(String uniqueTaskId);
}

class PlatformWebsiteUpdateScheduler implements WebsiteUpdateScheduler {
  const PlatformWebsiteUpdateScheduler();

  static const MethodChannel _channel =
      MethodChannel('com.yourname.deardiary/website_updater');

  @override
  Future<void> scheduleUniqueNetworkConstrained({
    required String uniqueTaskId,
    required Duration minInterval,
  }) async {
    try {
      await _channel.invokeMethod<void>('scheduleUniqueDailyCheck', {
        'taskId': uniqueTaskId,
        'intervalHours': minInterval.inHours,
        'requiresNetwork': true,
      });
    } catch (_) {
      // Safe no-op when native channel is absent (e.g., Linux/tests); overdue
      // foreground checks still reconcile via the exact same deduplicated path.
    }
  }

  @override
  Future<void> cancelUnique(String uniqueTaskId) async {
    try {
      await _channel.invokeMethod<void>('cancelUniqueDailyCheck', {
        'taskId': uniqueTaskId,
      });
    } catch (_) {}
  }
}

/// Interface for inspecting installed Android app identity and invoking explicit
/// Android package installation after integrity and signing verification.
/// NEVER performs silent installs, forces uninstall, or clears app data.
abstract class WebsiteApkInstaller {
  Future<String?> getInstalledSigningCertSha256();

  Future<InstalledAndroidAppInfo?> getInstalledAppInfo() async => null;

  Future<Directory?> getUpdateCacheDirectory() async => null;

  /// Optional human-readable error detail when [requestExplicitInstall] returns
  /// [ApkInstallOutcome.launchFailed].
  String? get lastInstallError => null;

  Future<ApkInstallOutcome> requestExplicitInstall({
    required File verifiedApk,
    required AppReleaseMetadata metadata,
  });
}

class PlatformWebsiteApkInstaller implements WebsiteApkInstaller {
  const PlatformWebsiteApkInstaller({this.isAndroidOverride});

  static const MethodChannel _channel =
      MethodChannel('com.yourname.deardiary/website_updater');

  static String? _lastNativeInstallError;

  final bool? isAndroidOverride;

  bool get _isAndroid => isAndroidOverride ?? Platform.isAndroid;

  @override
  String? get lastInstallError => _lastNativeInstallError;

  @override
  Future<InstalledAndroidAppInfo?> getInstalledAppInfo() async {
    if (!_isAndroid) return null;
    try {
      final raw =
          await _channel.invokeMethod<Map<Object?, Object?>>('getInstalledAppInfo');
      if (raw == null) return null;
      return InstalledAndroidAppInfo.fromMap(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> getInstalledSigningCertSha256() async {
    if (!_isAndroid) return null;
    try {
      final cert = await _channel.invokeMethod<String>('getInstalledSigningSha256');
      if (cert == null || cert.trim().isEmpty) return null;
      return cert.trim().toLowerCase().replaceAll(':', '');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Directory?> getUpdateCacheDirectory() async {
    if (!_isAndroid) return null;
    try {
      final path = await _channel.invokeMethod<String>('getUpdateCacheDir');
      if (path == null || path.trim().isEmpty) return null;
      final dir = Directory(path.trim());
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<ApkInstallOutcome> requestExplicitInstall({
    required File verifiedApk,
    required AppReleaseMetadata metadata,
  }) async {
    _lastNativeInstallError = null;
    if (!_isAndroid) {
      return ApkInstallOutcome.unsupportedPlatform;
    }
    try {
      final result = await _channel.invokeMethod<String>('launchApkInstaller', {
        'filePath': verifiedApk.path,
        'packageId': metadata.packageId,
        'expectedSigningSha256': metadata.signingCertSha256,
        'minVersionCode': metadata.versionCode,
      });
      if (result != null && result.startsWith('launch_failed:')) {
        _lastNativeInstallError =
            result.substring('launch_failed:'.length).trim();
        return ApkInstallOutcome.launchFailed;
      }
      return switch (result) {
        'launched' => ApkInstallOutcome.launchedConfirmation,
        'permission_denied' => ApkInstallOutcome.permissionDenied,
        'signature_mismatch' => ApkInstallOutcome.signatureMismatch,
        'package_mismatch' => ApkInstallOutcome.packageMismatch,
        'downgrade_blocked' => ApkInstallOutcome.downgradeBlocked,
        'abi_mismatch' => ApkInstallOutcome.abiMismatch,
        'invalid_apk' => ApkInstallOutcome.invalidApk,
        'cancelled' => ApkInstallOutcome.cancelled,
        _ => () {
          _lastNativeInstallError =
              'Unexpected installer response: ${result ?? 'null'}';
          return ApkInstallOutcome.launchFailed;
        }(),
      };
    } on MissingPluginException {
      _lastNativeInstallError =
          'Native Android updater channel is not registered in this installed build. Install the latest APK directly once to enable in-app upgrades.';
      return ApkInstallOutcome.launchFailed;
    } on PlatformException catch (e) {
      _lastNativeInstallError = e.message ?? e.code;
      return ApkInstallOutcome.launchFailed;
    } catch (e) {
      _lastNativeInstallError = e.toString();
      return ApkInstallOutcome.launchFailed;
    }
  }
}

/// Immutable state exposed to `Settings → About → Updates` and the dismissible
/// in-app update notice banner.
class WebsiteUpdateState {
  const WebsiteUpdateState({
    required this.channel,
    required this.isDebugBuild,
    required this.autoCheckEnabled,
    this.isChecking = false,
    this.isDownloading = false,
    this.isInstalling = false,
    this.downloadProgress,
    this.lastAttemptAtUtc,
    this.lastSuccessfulCheckAtUtc,
    this.availableRelease,
    this.dismissedVersionCode,
    this.dismissedAtUtc,
    this.verifiedApkPath,
    this.statusMessage,
    this.errorMessage,
  });

  final String channel;
  final bool isDebugBuild;
  final bool autoCheckEnabled;
  final bool isChecking;
  final bool isDownloading;
  final bool isInstalling;
  final double? downloadProgress;
  final DateTime? lastAttemptAtUtc;
  final DateTime? lastSuccessfulCheckAtUtc;
  final AppReleaseMetadata? availableRelease;
  final int? dismissedVersionCode;
  final DateTime? dismissedAtUtc;
  final String? verifiedApkPath;
  final String? statusMessage;
  final String? errorMessage;

  /// Official website release builds ONLY (keeps store & debug builds out).
  bool get isWebsiteChannel => channel.toLowerCase() == 'website';
  bool get isAutoPolicySupported => isWebsiteChannel && !isDebugBuild;

  /// True when an un-dismissed (or 24h-post-dismissal) newer compatible
  /// website release should display the dismissible in-app notice.
  bool shouldShowNoticeAt(DateTime nowUtc) {
    if (!isWebsiteChannel || availableRelease == null) return false;
    final ver = availableRelease!.versionCode;
    if (dismissedVersionCode == ver && dismissedAtUtc != null) {
      if (nowUtc.difference(dismissedAtUtc!) < kWebsiteUpdateMinInterval) {
        return false;
      }
    }
    return true;
  }

  WebsiteUpdateState copyWith({
    bool? autoCheckEnabled,
    bool? isChecking,
    bool? isDownloading,
    bool? isInstalling,
    double? downloadProgress,
    bool clearDownloadProgress = false,
    DateTime? lastAttemptAtUtc,
    DateTime? lastSuccessfulCheckAtUtc,
    AppReleaseMetadata? availableRelease,
    bool clearAvailableRelease = false,
    int? dismissedVersionCode,
    bool clearDismissed = false,
    DateTime? dismissedAtUtc,
    String? verifiedApkPath,
    bool clearVerifiedApk = false,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return WebsiteUpdateState(
      channel: channel,
      isDebugBuild: isDebugBuild,
      autoCheckEnabled: autoCheckEnabled ?? this.autoCheckEnabled,
      isChecking: isChecking ?? this.isChecking,
      isDownloading: isDownloading ?? this.isDownloading,
      isInstalling: isInstalling ?? this.isInstalling,
      downloadProgress: clearDownloadProgress
          ? null
          : (downloadProgress ?? this.downloadProgress),
      lastAttemptAtUtc: lastAttemptAtUtc ?? this.lastAttemptAtUtc,
      lastSuccessfulCheckAtUtc:
          lastSuccessfulCheckAtUtc ?? this.lastSuccessfulCheckAtUtc,
      availableRelease: clearAvailableRelease
          ? null
          : (availableRelease ?? this.availableRelease),
      dismissedVersionCode: clearDismissed
          ? null
          : (dismissedVersionCode ?? this.dismissedVersionCode),
      dismissedAtUtc:
          clearDismissed ? null : (dismissedAtUtc ?? this.dismissedAtUtc),
      verifiedApkPath: clearVerifiedApk
          ? null
          : (verifiedApkPath ?? this.verifiedApkPath),
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Settled Automatic 24-Hour Website Update Policy Coordinator (Section 10).
///
/// Enforces:
/// - Default ON for official website release builds ONLY.
/// - Zero automatic requests or tasks on Play Store (`play`) or debug builds.
/// - Reads actual installed Android `versionCode`, ABI, supported ABIs, SDK,
///   and signing certificate natively before selecting or installing updates.
/// - Unique network-constrained 24h task + deduplicated overdue foreground check.
/// - Separate persistence for `lastAttemptAtUtc` and `lastSuccessfulCheckAtUtc`.
/// - Opt-out cancels scheduled work & blocks automatic foreground checks while
///   keeping manual `Check for Updates` available on demand.
/// - Dismissing a version suppresses notices until the next daily check.
/// - NEVER downloads an APK automatically — download runs ONLY on user tap.
/// - NEVER forces uninstall or clears app data.
class WebsiteUpdateCoordinator extends Notifier<WebsiteUpdateState> {
  WebsiteUpdateCoordinator({
    AppUpdateService? updateService,
    WebsiteUpdateScheduler? scheduler,
    WebsiteApkInstaller? installer,
    DateTime Function()? clock,
    Future<bool> Function()? isNetworkAvailable,
    this.channel = kDistributionChannel,
    this.isDebugBuild = kDebugMode,
    this.currentVersionCode = AppConstants.appVersionCode,
    this.deviceAndroidSdk,
    this.installedAbi,
    this.supportedAbis = const <String>[],
  })  : _updateService = updateService ??
            AppUpdateService(channel: channel),
        _scheduler = scheduler ?? const PlatformWebsiteUpdateScheduler(),
        _installer = installer ?? const PlatformWebsiteApkInstaller(),
        _clock = clock ?? (() => DateTime.now().toUtc()),
        _isNetworkAvailable = isNetworkAvailable ?? _defaultNetworkProbe;

  static const String _prefAutoEnabled = 'dear_diary.updater.auto_enabled.v1';
  static const String _prefLastAttemptMs = 'dear_diary.updater.last_attempt_ms.v1';
  static const String _prefLastSuccessMs = 'dear_diary.updater.last_success_ms.v1';
  static const String _prefDismissedVer = 'dear_diary.updater.dismissed_ver.v1';
  static const String _prefDismissedAtMs = 'dear_diary.updater.dismissed_at_ms.v1';
  static const String _prefPendingRelease = 'dear_diary.updater.pending_release.v1';
  static const String _prefVerifiedApkPath = 'dear_diary.updater.verified_apk_path.v1';
  static const String _prefVerifiedApkCode = 'dear_diary.updater.verified_apk_code.v1';

  final AppUpdateService _updateService;
  final WebsiteUpdateScheduler _scheduler;
  final WebsiteApkInstaller _installer;
  final DateTime Function() _clock;
  final Future<bool> Function() _isNetworkAvailable;
  final String channel;
  final bool isDebugBuild;
  final int currentVersionCode;
  final int? deviceAndroidSdk;
  final String? installedAbi;
  final List<String> supportedAbis;

  Future<UpdateCheckResult?>? _inFlightCheck;
  bool _cancelDownloadFlag = false;
  bool _hydrated = false;
  InstalledAndroidAppInfo? _cachedInstalledInfo;

  static Future<bool> _defaultNetworkProbe() async {
    try {
      final result = await InternetAddress.lookup('aurlabs.online')
          .timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<InstalledAndroidAppInfo?> _resolveInstalledAppInfo() async {
    if (_cachedInstalledInfo != null) return _cachedInstalledInfo;
    try {
      _cachedInstalledInfo = await _installer.getInstalledAppInfo();
    } catch (_) {}
    return _cachedInstalledInfo;
  }

  int _effectiveVersionCode(InstalledAndroidAppInfo? info) {
    if (info != null && info.versionCode > 0) return info.versionCode;
    return currentVersionCode;
  }

  @override
  WebsiteUpdateState build() {
    final supported = channel.toLowerCase() == 'website' && !isDebugBuild;
    if (!_hydrated) {
      _hydrated = true;
      Future.microtask(hydrate);
    }
    return WebsiteUpdateState(
      channel: channel,
      isDebugBuild: isDebugBuild,
      autoCheckEnabled: supported,
    );
  }

  Future<void> hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final installedInfo = await _resolveInstalledAppInfo();
      final effectiveCode = _effectiveVersionCode(installedInfo);
      final supported = state.isAutoPolicySupported;
      final savedAuto = prefs.getBool(_prefAutoEnabled);
      final autoEnabled = supported ? (savedAuto ?? true) : false;

      final lastAttemptMs = prefs.getInt(_prefLastAttemptMs);
      final lastSuccessMs = prefs.getInt(_prefLastSuccessMs);
      final dismissedVer = prefs.getInt(_prefDismissedVer);
      final dismissedAtMs = prefs.getInt(_prefDismissedAtMs);
      final pendingRaw = prefs.getString(_prefPendingRelease);
      final savedApkPath = prefs.getString(_prefVerifiedApkPath);
      final savedApkCode = prefs.getInt(_prefVerifiedApkCode);

      AppReleaseMetadata? pending;
      String? restoredVerifiedApkPath;
      if (pendingRaw != null && pendingRaw.isNotEmpty) {
        try {
          final parsed =
              AppReleaseMetadata.fromJson(jsonDecode(pendingRaw) as Map<String, dynamic>);
          if (parsed.versionCode > effectiveCode) {
            pending = parsed;
            if (savedApkPath != null &&
                savedApkPath.isNotEmpty &&
                savedApkCode == parsed.versionCode &&
                File(savedApkPath).existsSync()) {
              restoredVerifiedApkPath = savedApkPath;
            } else if (savedApkPath != null) {
              await prefs.remove(_prefVerifiedApkPath);
              await prefs.remove(_prefVerifiedApkCode);
            }
          } else {
            // In-place upgrade succeeded — clear stale pending notice & cached APK record!
            await prefs.remove(_prefPendingRelease);
            await prefs.remove(_prefVerifiedApkPath);
            await prefs.remove(_prefVerifiedApkCode);
          }
        } catch (_) {}
      }

      state = state.copyWith(
        autoCheckEnabled: autoEnabled,
        lastAttemptAtUtc: lastAttemptMs != null
            ? DateTime.fromMillisecondsSinceEpoch(lastAttemptMs, isUtc: true)
            : null,
        lastSuccessfulCheckAtUtc: lastSuccessMs != null
            ? DateTime.fromMillisecondsSinceEpoch(lastSuccessMs, isUtc: true)
            : null,
        dismissedVersionCode: dismissedVer,
        dismissedAtUtc: dismissedAtMs != null
            ? DateTime.fromMillisecondsSinceEpoch(dismissedAtMs, isUtc: true)
            : null,
        availableRelease: pending,
        verifiedApkPath: restoredVerifiedApkPath,
        statusMessage: restoredVerifiedApkPath != null && pending != null
            ? 'Ready to install v${pending.versionName}'
            : null,
      );

      if (supported) {
        if (autoEnabled) {
          await _scheduler.scheduleUniqueNetworkConstrained(
            uniqueTaskId: kWebsiteUpdateUniqueTaskId,
            minInterval: kWebsiteUpdateMinInterval,
          );
        } else {
          await _scheduler.cancelUnique(kWebsiteUpdateUniqueTaskId);
        }
      }
    } catch (_) {}
  }

  /// Toggle accessible under Settings → About → Updates.
  /// Switching off cancels scheduled work and blocks foreground automatic checks.
  Future<void> setAutoCheckEnabled(bool enabled) async {
    if (!state.isAutoPolicySupported) {
      state = state.copyWith(autoCheckEnabled: false);
      return;
    }
    state = state.copyWith(autoCheckEnabled: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefAutoEnabled, enabled);
    } catch (_) {}

    if (enabled) {
      await _scheduler.scheduleUniqueNetworkConstrained(
        uniqueTaskId: kWebsiteUpdateUniqueTaskId,
        minInterval: kWebsiteUpdateMinInterval,
      );
    } else {
      await _scheduler.cancelUnique(kWebsiteUpdateUniqueTaskId);
    }
  }

  /// True when the 24h minimum interval has elapsed (or no successful check has
  /// occurred yet) and an automatic check is overdue.
  bool isAutomaticCheckOverdue() {
    if (!state.isAutoPolicySupported || !state.autoCheckEnabled) return false;
    final now = _clock();
    final lastSuccess = state.lastSuccessfulCheckAtUtc;
    final lastAttempt = state.lastAttemptAtUtc;
    if (lastSuccess != null &&
        now.difference(lastSuccess) < kWebsiteUpdateMinInterval) {
      return false;
    }
    if (lastAttempt != null &&
        lastSuccess != null &&
        lastAttempt.isAfter(lastSuccess) &&
        now.difference(lastAttempt) < kWebsiteUpdateMinInterval) {
      return false;
    }
    return true;
  }

  /// Invoked when the app opens or background daily work fires.
  /// Deduplicates concurrent requests, respects network constraints, honors
  /// opt-out, keeps store/debug builds out, and NEVER downloads an APK.
  Future<UpdateCheckResult?> runAutomaticCheckIfDue() {
    if (!state.isAutoPolicySupported || !state.autoCheckEnabled) {
      return Future.value(null);
    }
    if (_inFlightCheck != null) return _inFlightCheck!;
    if (!isAutomaticCheckOverdue()) return Future.value(null);

    final fut = _executeCheck(isManual: false);
    _inFlightCheck = fut;
    fut.whenComplete(() {
      if (identical(_inFlightCheck, fut)) {
        _inFlightCheck = null;
      }
    });
    return fut;
  }

  /// On-demand Check for Updates (always available on website builds even when
  /// automatic daily checks are toggled off or a prior version was dismissed).
  Future<UpdateCheckResult?> checkManually() {
    if (!state.isWebsiteChannel) {
      state = state.copyWith(
        errorMessage:
            'Updates for store installations are managed by the app store.',
      );
      return Future.value(null);
    }
    if (_inFlightCheck != null) return _inFlightCheck!;
    final fut = _executeCheck(isManual: true);
    _inFlightCheck = fut;
    fut.whenComplete(() {
      if (identical(_inFlightCheck, fut)) {
        _inFlightCheck = null;
      }
    });
    return fut;
  }

  Future<UpdateCheckResult?> _executeCheck({required bool isManual}) async {
    final online = await _isNetworkAvailable();
    if (!online) {
      if (isManual) {
        state = state.copyWith(
          errorMessage: 'Offline: connect to the internet to check for updates.',
          clearStatusMessage: true,
        );
      }
      // Network-constrained: do NOT burn the 24h window when offline so
      // offline recovery succeeds immediately once connectivity returns!
      return null;
    }

    final attemptTime = _clock();
    state = state.copyWith(
      isChecking: true,
      lastAttemptAtUtc: attemptTime,
      clearErrorMessage: true,
      clearStatusMessage: true,
    );
    await _saveTimestamp(_prefLastAttemptMs, attemptTime);

    final installedInfo = await _resolveInstalledAppInfo();
    final installedCert = (installedInfo != null &&
            installedInfo.signingCertSha256.isNotEmpty)
        ? installedInfo.signingCertSha256
        : await _installer.getInstalledSigningCertSha256();
    final effectiveCode = _effectiveVersionCode(installedInfo);
    final effectiveSdk = (installedInfo != null && installedInfo.sdkInt > 0)
        ? installedInfo.sdkInt
        : deviceAndroidSdk;
    final effectiveAbi = installedInfo?.installedAbi ?? installedAbi;
    final effectiveSupportedAbis = (installedInfo != null &&
            installedInfo.supportedAbis.isNotEmpty)
        ? installedInfo.supportedAbis
        : supportedAbis;
    final effectivePkg =
        (installedInfo != null && installedInfo.packageId.isNotEmpty)
            ? installedInfo.packageId
            : null;

    final result = await _updateService.checkForUpdates(
      currentVersionCode: effectiveCode,
      deviceAndroidSdk: effectiveSdk,
      installedSigningCertSha256: installedCert,
      installedAbi: effectiveAbi,
      supportedAbis: effectiveSupportedAbis,
      installedPackageId: effectivePkg,
    );

    if (result.error != null) {
      // Failure preserves lastSuccessfulCheckAtUtc unchanged!
      state = state.copyWith(
        isChecking: false,
        errorMessage: result.error,
      );
      return result;
    }

    final successTime = _clock();
    await _saveTimestamp(_prefLastSuccessMs, successTime);

    if (result.updateAvailable && result.release != null) {
      await _savePendingRelease(result.release!);
      final shouldClearDismiss = isManual ||
          (state.dismissedVersionCode != null &&
              state.dismissedVersionCode != result.release!.versionCode);
      state = state.copyWith(
        isChecking: false,
        lastSuccessfulCheckAtUtc: successTime,
        availableRelease: result.release,
        clearDismissed: shouldClearDismiss,
        statusMessage:
            'Version ${result.release!.versionName} (${result.release!.selectedAbi}) is available.',
      );
    } else {
      await _clearPendingRelease();
      state = state.copyWith(
        isChecking: false,
        lastSuccessfulCheckAtUtc: successTime,
        clearAvailableRelease: true,
        statusMessage: 'You are up to date.',
      );
    }

    // Re-ensure unique scheduled task after reboot/check if enabled
    if (state.isAutoPolicySupported && state.autoCheckEnabled) {
      await _scheduler.scheduleUniqueNetworkConstrained(
        uniqueTaskId: kWebsiteUpdateUniqueTaskId,
        minInterval: kWebsiteUpdateMinInterval,
      );
    }

    return result;
  }

  /// Dismisses the in-app banner for the current available version until the
  /// next daily check (manual Check for Updates still surfaces it on demand).
  Future<void> dismissCurrentNotice() async {
    final release = state.availableRelease;
    if (release == null) return;
    final now = _clock();
    state = state.copyWith(
      dismissedVersionCode: release.versionCode,
      dismissedAtUtc: now,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefDismissedVer, release.versionCode);
      await prefs.setInt(_prefDismissedAtMs, now.millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// User-initiated streaming APK download & integrity verification. NEVER
  /// invoked automatically during background or foreground checks.
  Future<File?> downloadAvailableRelease({Directory? targetDir}) async {
    final release = state.availableRelease;
    if (!state.isWebsiteChannel || release == null || state.isDownloading) {
      return null;
    }
    final installedInfo = await _resolveInstalledAppInfo();
    final effectiveCode = _effectiveVersionCode(installedInfo);
    if (release.versionCode <= effectiveCode) {
      state = state.copyWith(
        errorMessage: 'Downgrade blocked: release is not newer than installed build.',
      );
      return null;
    }

    _cancelDownloadFlag = false;
    state = state.copyWith(
      isDownloading: true,
      downloadProgress: 0.0,
      clearVerifiedApk: true,
      clearErrorMessage: true,
      statusMessage:
          'Downloading v${release.versionName} (${release.selectedAbi})…',
    );

    try {
      final resolvedDir =
          targetDir ?? await _installer.getUpdateCacheDirectory();
      final file = await _updateService.downloadAndVerifyApk(
        release: release,
        targetDir: resolvedDir,
        onProgress: (p) {
          state = state.copyWith(downloadProgress: p);
        },
        isCancelled: () => _cancelDownloadFlag,
      );
      await _saveVerifiedApk(file.path, release.versionCode);
      state = state.copyWith(
        isDownloading: false,
        downloadProgress: 1.0,
        verifiedApkPath: file.path,
        statusMessage: 'Ready to install v${release.versionName}',
      );
      return file;
    } catch (e) {
      final cancelled = _cancelDownloadFlag;
      await _clearVerifiedApk();
      state = state.copyWith(
        isDownloading: false,
        clearDownloadProgress: true,
        clearVerifiedApk: true,
        statusMessage: cancelled ? 'Download cancelled.' : null,
        errorMessage: cancelled ? null : e.toString(),
      );
      return null;
    }
  }

  void cancelDownload() {
    if (state.isDownloading) {
      _cancelDownloadFlag = true;
    }
  }

  /// Hands a locally verified APK to the explicit Android installer UI after
  /// confirming package ID, signing identity, ABI compatibility, and strictly
  /// increasing versionCode. Never forces uninstall or clears app data.
  Future<ApkInstallOutcome> launchVerifiedInstall() async {
    final path = state.verifiedApkPath;
    final release = state.availableRelease;
    if (path == null || release == null || state.isInstalling) {
      return ApkInstallOutcome.cancelled;
    }
    final file = File(path);
    if (!await file.exists()) {
      await _clearVerifiedApk();
      state = state.copyWith(
        clearVerifiedApk: true,
        errorMessage: 'Verified APK file is no longer available. Please download again.',
      );
      return ApkInstallOutcome.cancelled;
    }

    final installedInfo = await _resolveInstalledAppInfo();
    final effectiveCode = _effectiveVersionCode(installedInfo);
    if (release.versionCode <= effectiveCode) {
      await _clearVerifiedApk();
      state = state.copyWith(
        clearVerifiedApk: true,
        errorMessage:
            'Install blocked: downloaded APK version is not newer than this installation.',
      );
      return ApkInstallOutcome.downgradeBlocked;
    }

    state = state.copyWith(
      isInstalling: true,
      clearErrorMessage: true,
      statusMessage: 'Verifying package & opening Android installer…',
    );

    final outcome = await _installer.requestExplicitInstall(
      verifiedApk: file,
      metadata: release,
    );
    switch (outcome) {
      case ApkInstallOutcome.launchedConfirmation:
        state = state.copyWith(
          isInstalling: false,
          clearErrorMessage: true,
          statusMessage: 'Android installer opened for your confirmation.',
        );
      case ApkInstallOutcome.permissionDenied:
        state = state.copyWith(
          isInstalling: false,
          clearStatusMessage: true,
          errorMessage:
              'Install permission denied. Enable "Allow from this source" for Dear Diary in Android settings, then return and tap Ready to install again.',
        );
      case ApkInstallOutcome.signatureMismatch:
        await _clearVerifiedApk();
        state = state.copyWith(
          isInstalling: false,
          clearVerifiedApk: true,
          errorMessage:
              'Install blocked: APK signing certificate does not match this installation.',
        );
      case ApkInstallOutcome.packageMismatch:
        await _clearVerifiedApk();
        state = state.copyWith(
          isInstalling: false,
          clearVerifiedApk: true,
          errorMessage:
              'Install blocked: APK package ID does not match Dear Diary.',
        );
      case ApkInstallOutcome.downgradeBlocked:
        await _clearVerifiedApk();
        state = state.copyWith(
          isInstalling: false,
          clearVerifiedApk: true,
          errorMessage:
              'Install blocked: APK versionCode is not newer than this installation.',
        );
      case ApkInstallOutcome.abiMismatch:
        await _clearVerifiedApk();
        state = state.copyWith(
          isInstalling: false,
          clearVerifiedApk: true,
          errorMessage:
              'Install blocked: downloaded APK architecture is incompatible with this device.',
        );
      case ApkInstallOutcome.invalidApk:
        await _clearVerifiedApk();
        state = state.copyWith(
          isInstalling: false,
          clearVerifiedApk: true,
          errorMessage:
              'Install blocked: downloaded APK file is invalid or corrupted.',
        );
      case ApkInstallOutcome.launchFailed:
        final detail = _installer.lastInstallError;
        state = state.copyWith(
          isInstalling: false,
          clearStatusMessage: true,
          errorMessage: (detail != null && detail.isNotEmpty)
              ? 'Could not open Android installer: $detail'
              : 'Could not open Android installer. Check "Install unknown apps" permission and try again.',
        );
      case ApkInstallOutcome.cancelled:
        state = state.copyWith(
          isInstalling: false,
          statusMessage: 'Installation cancelled.',
        );
      case ApkInstallOutcome.unsupportedPlatform:
        state = state.copyWith(
          isInstalling: false,
          statusMessage: 'APK verified at $path (install on an Android device).',
        );
    }
    return outcome;
  }

  Future<void> _saveVerifiedApk(String path, int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefVerifiedApkPath, path);
      await prefs.setInt(_prefVerifiedApkCode, versionCode);
    } catch (_) {}
  }

  Future<void> _clearVerifiedApk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefVerifiedApkPath);
      await prefs.remove(_prefVerifiedApkCode);
    } catch (_) {}
  }

  Future<void> _saveTimestamp(String key, DateTime dt) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(key, dt.millisecondsSinceEpoch);
    } catch (_) {}
  }

  Future<void> _savePendingRelease(AppReleaseMetadata release) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefPendingRelease, jsonEncode(release.toJson()));
    } catch (_) {}
  }

  Future<void> _clearPendingRelease() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefPendingRelease);
      await prefs.remove(_prefVerifiedApkPath);
      await prefs.remove(_prefVerifiedApkCode);
    } catch (_) {}
  }
}

final websiteUpdateProvider =
    NotifierProvider<WebsiteUpdateCoordinator, WebsiteUpdateState>(
  WebsiteUpdateCoordinator.new,
);
