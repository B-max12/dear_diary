import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;

/// Build distribution channel: `'website'` (aurlabs.online) or `'play'` (Play Store).
/// Store builds stay strictly on the Play channel and hide website APK updater UI.
const String kDistributionChannel = String.fromEnvironment(
  'DISTRIBUTION_CHANNEL',
  defaultValue: 'website',
);

const String kExpectedAndroidPackageId = 'com.yourname.deardiary';
const String kOfficialWebsiteProductUrl = 'https://aurlabs.online/dear-diary';
const String kOfficialUpdateMetadataUrl =
    'https://aurlabs.online/dear-diary/release.json';

/// Trusted signing certificate SHA-256 fingerprint for release APK verification
/// (overridable at build time via `--dart-define=RELEASE_SIGNING_SHA256=...`,
/// never embedding any private key!).
const String kTrustedReleaseSigningSha256 = String.fromEnvironment(
  'RELEASE_SIGNING_SHA256',
  defaultValue: '',
);

/// Canonicalizes ABI strings across Android, GitHub Releases, and manifests.
String normalizeAndroidAbi(String? raw) {
  final cleaned = (raw ?? '').trim().toLowerCase();
  return switch (cleaned) {
    '' || 'universal' || 'fat' || 'all' => 'universal',
    'arm64-v8a' || 'arm64' || 'aarch64' => 'arm64-v8a',
    'armeabi-v7a' || 'armv7' || 'armeabi' || 'arm' => 'armeabi-v7a',
    'x86_64' || 'x64' || 'amd64' => 'x86_64',
    _ => cleaned,
  };
}

const Set<String> kSupportedUpdateAbis = {
  'universal',
  'arm64-v8a',
  'armeabi-v7a',
  'x86_64',
};

/// Runtime metadata read natively from Android's PackageManager & installed APK.
class InstalledAndroidAppInfo {
  const InstalledAndroidAppInfo({
    required this.packageId,
    required this.versionName,
    required this.versionCode,
    required this.signingCertSha256,
    required this.installedAbi,
    required this.supportedAbis,
    required this.sdkInt,
  });

  final String packageId;
  final String versionName;
  final int versionCode;
  final String signingCertSha256;
  final String installedAbi;
  final List<String> supportedAbis;
  final int sdkInt;

  factory InstalledAndroidAppInfo.fromMap(Map<Object?, Object?> map) {
    final rawSupported = map['supportedAbis'];
    final supported = rawSupported is List
        ? rawSupported
            .map((e) => normalizeAndroidAbi(e?.toString()))
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];
    return InstalledAndroidAppInfo(
      packageId: (map['packageId']?.toString() ?? '').trim(),
      versionName: (map['versionName']?.toString() ?? '').trim(),
      versionCode: (map['versionCode'] as num?)?.toInt() ?? 0,
      signingCertSha256: (map['signingCertSha256']?.toString() ?? '')
          .trim()
          .toLowerCase()
          .replaceAll(':', ''),
      installedAbi: normalizeAndroidAbi(map['installedAbi']?.toString()),
      supportedAbis: supported,
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Single downloadable APK artifact for a specific ABI (or `universal`).
class ApkArtifactMetadata {
  const ApkArtifactMetadata({
    required this.abi,
    required this.versionCode,
    required this.apkUrl,
    required this.sha256Hex,
    required this.sizeBytes,
  });

  final String abi;
  final int versionCode;
  final String apkUrl;
  final String sha256Hex;
  final int sizeBytes;

  Map<String, dynamic> toJson() => {
        'abi': abi,
        'versionCode': versionCode,
        'apkUrl': apkUrl,
        'sha256': sha256Hex,
        'sizeBytes': sizeBytes,
      };

  factory ApkArtifactMetadata.fromJson(
    Map<String, dynamic> json, {
    String? fallbackAbi,
    int? fallbackVersionCode,
  }) {
    final abi = normalizeAndroidAbi(
      (json['abi'] as String?) ?? fallbackAbi ?? 'universal',
    );
    if (!kSupportedUpdateAbis.contains(abi)) {
      throw FormatException('Unsupported APK architecture "$abi".');
    }
    final versionCode =
        (json['versionCode'] as num?)?.toInt() ?? fallbackVersionCode ?? 0;
    if (versionCode <= 0) {
      throw FormatException('Invalid versionCode for $abi artifact.');
    }
    final apkUrl = (json['apkUrl'] as String? ?? '').trim();
    if (!AppReleaseMetadata.isTrustedApkUrl(apkUrl)) {
      throw FormatException('Untrusted APK download URL: $apkUrl');
    }
    final sha256Hex = (json['sha256'] as String? ?? '').trim().toLowerCase();
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256Hex)) {
      throw FormatException('Missing or invalid APK SHA-256 digest for $abi.');
    }
    final sizeBytes = (json['sizeBytes'] as num?)?.toInt() ?? 0;
    return ApkArtifactMetadata(
      abi: abi,
      versionCode: versionCode,
      apkUrl: apkUrl,
      sha256Hex: sha256Hex,
      sizeBytes: sizeBytes,
    );
  }
}

/// Result of matching a multi-ABI release manifest against an installed build.
enum ArtifactSelectionStatus {
  compatibleUpgrade,
  upToDate,
  incompatibleArchitecture,
}

class ArtifactSelectionResult {
  const ArtifactSelectionResult({
    required this.status,
    this.resolvedRelease,
    this.reason,
  });

  final ArtifactSelectionStatus status;
  final AppReleaseMetadata? resolvedRelease;
  final String? reason;
}

/// Verified release metadata returned from the trusted HTTPS manifest.
///
/// Supports both legacy flat single-APK manifests and multi-ABI `artifacts`
/// manifests (`universal`, `arm64-v8a`, `armeabi-v7a`, `x86_64`).
class AppReleaseMetadata {
  const AppReleaseMetadata({
    required this.packageId,
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.sha256Hex,
    required this.sizeBytes,
    required this.changelog,
    required this.signingCertSha256,
    this.minAndroidSdk,
    this.selectedAbi = 'universal',
    this.artifacts = const <String, ApkArtifactMetadata>{},
  });

  final String packageId;
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String sha256Hex;
  final int sizeBytes;
  final String changelog;
  final String signingCertSha256;
  final int? minAndroidSdk;
  final String selectedAbi;
  final Map<String, ApkArtifactMetadata> artifacts;

  /// All candidate APK artifacts available in this release (always non-empty).
  Map<String, ApkArtifactMetadata> get effectiveArtifacts {
    if (artifacts.isNotEmpty) return artifacts;
    final abi = normalizeAndroidAbi(selectedAbi);
    return {
      abi: ApkArtifactMetadata(
        abi: abi,
        versionCode: versionCode,
        apkUrl: apkUrl,
        sha256Hex: sha256Hex,
        sizeBytes: sizeBytes,
      ),
    };
  }

  /// Returns a copy bound to [artifact] for download & installation.
  AppReleaseMetadata withSelectedArtifact(ApkArtifactMetadata artifact) {
    return AppReleaseMetadata(
      packageId: packageId,
      versionName: versionName,
      versionCode: artifact.versionCode,
      apkUrl: artifact.apkUrl,
      sha256Hex: artifact.sha256Hex,
      sizeBytes: artifact.sizeBytes,
      changelog: changelog,
      signingCertSha256: signingCertSha256,
      minAndroidSdk: minAndroidSdk,
      selectedAbi: artifact.abi,
      artifacts: effectiveArtifacts,
    );
  }

  /// Selects a compatible APK artifact for this device & installed build:
  /// - Never selects an ABI unsupported by the device.
  /// - Never selects an artifact with `versionCode <= installedVersionCode`
  ///   (crucial when split-ABI builds carry ABI offsets such as 1000/2000/4000).
  /// - Prefers matching the installed ABI track (`universal` -> `universal`,
  ///   `arm64-v8a` -> `arm64-v8a`, `armeabi-v7a` -> `armeabi-v7a`,
  ///   `x86_64` -> `x86_64`), falling back to the highest-priority supported
  ///   ABI or Universal only when strictly increasing `versionCode` holds.
  ArtifactSelectionResult selectCompatibleArtifact({
    required int installedVersionCode,
    String? installedAbi,
    List<String> supportedAbis = const <String>[],
  }) {
    final all = effectiveArtifacts;
    final normInstalledAbi =
        installedAbi == null || installedAbi.trim().isEmpty
            ? null
            : normalizeAndroidAbi(installedAbi);
    final normSupported = supportedAbis
        .map(normalizeAndroidAbi)
        .where((a) => a.isNotEmpty && a != 'universal')
        .toList();

    bool isDeviceCompatible(ApkArtifactMetadata art) {
      if (art.abi == 'universal') return true;
      if (normSupported.isNotEmpty) {
        return normSupported.contains(art.abi);
      }
      if (normInstalledAbi != null && normInstalledAbi != 'universal') {
        return art.abi == normInstalledAbi;
      }
      return true;
    }

    final deviceCompatible = all.values.where(isDeviceCompatible).toList();
    if (deviceCompatible.isEmpty) {
      final wanted = normInstalledAbi ??
          (normSupported.isNotEmpty ? normSupported.first : 'this device');
      return ArtifactSelectionResult(
        status: ArtifactSelectionStatus.incompatibleArchitecture,
        reason:
            'No compatible APK architecture in v$versionName for $wanted.',
      );
    }

    // Build ordered preference list of ABIs to consider for an in-place upgrade.
    final preference = <String>[];
    if (normInstalledAbi != null && kSupportedUpdateAbis.contains(normInstalledAbi)) {
      preference.add(normInstalledAbi);
    }
    for (final abi in normSupported) {
      if (!preference.contains(abi)) preference.add(abi);
    }
    if (!preference.contains('universal')) {
      preference.add('universal');
    }
    for (final art in deviceCompatible) {
      if (!preference.contains(art.abi)) preference.add(art.abi);
    }

    final byAbi = {for (final a in deviceCompatible) a.abi: a};

    // 1. Look for a strictly higher versionCode among compatible artifacts in
    //    exact preference order.
    for (final abi in preference) {
      final candidate = byAbi[abi];
      if (candidate != null && candidate.versionCode > installedVersionCode) {
        return ArtifactSelectionResult(
          status: ArtifactSelectionStatus.compatibleUpgrade,
          resolvedRelease: withSelectedArtifact(candidate),
        );
      }
    }

    // 2. None had versionCode > installedVersionCode. Distinguish between:
    //    (a) Already up to date on the same ABI track (e.g., arm64 2017 >= 2017,
    //        or universal 17 >= 17), vs
    //    (b) Incompatible ABI track (e.g., installed split arm64 2016 while the
    //        manifest only publishes universal 17 with no arm64 artifact).
    if (normInstalledAbi != null &&
        normInstalledAbi != 'universal' &&
        !byAbi.containsKey(normInstalledAbi)) {
      // Installed a split-ABI APK with an ABI offset (e.g. >= 1000) and the
      // manifest does not include a matching split artifact or a higher universal.
      final highestCompatible = deviceCompatible
          .map((a) => a.versionCode)
          .reduce((a, b) => a > b ? a : b);
      if (installedVersionCode >= 1000 && highestCompatible < 1000) {
        return ArtifactSelectionResult(
          status: ArtifactSelectionStatus.incompatibleArchitecture,
          reason:
              'Installed $normInstalledAbi build (code $installedVersionCode) requires a matching $normInstalledAbi APK or a higher versionCode in v$versionName.',
        );
      }
    }

    final sameTrack =
        (normInstalledAbi != null ? byAbi[normInstalledAbi] : null) ??
            deviceCompatible.first;
    return ArtifactSelectionResult(
      status: ArtifactSelectionStatus.upToDate,
      resolvedRelease: withSelectedArtifact(sameTrack),
    );
  }

  Map<String, dynamic> toJson() => {
        'packageId': packageId,
        'versionName': versionName,
        'versionCode': versionCode,
        'apkUrl': apkUrl,
        'sha256': sha256Hex,
        'sizeBytes': sizeBytes,
        'changelog': changelog,
        'signingCertSha256': signingCertSha256,
        'abi': selectedAbi,
        if (minAndroidSdk != null) 'minAndroidSdk': minAndroidSdk,
        if (artifacts.isNotEmpty)
          'artifacts': {
            for (final entry in artifacts.entries)
              entry.key: entry.value.toJson(),
          },
      };

  factory AppReleaseMetadata.fromJson(Map<String, dynamic> json) {
    final pkg = (json['packageId'] as String? ?? '').trim();
    final versionName = (json['versionName'] as String? ?? '').trim();
    final topVersionCode = (json['versionCode'] as num?)?.toInt() ?? 0;
    final topApkUrl = (json['apkUrl'] as String? ?? '').trim();
    final topSha256Hex = (json['sha256'] as String? ?? '').trim().toLowerCase();
    final topSizeBytes = (json['sizeBytes'] as num?)?.toInt() ?? 0;
    final topAbi = normalizeAndroidAbi(json['abi'] as String?);
    final changelog = (json['changelog'] as String? ?? '').trim();
    final cert = (json['signingCertSha256'] as String? ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(':', '');
    final minSdk = (json['minAndroidSdk'] as num?)?.toInt();

    if (pkg != kExpectedAndroidPackageId) {
      throw FormatException(
        'Untrusted package ID "$pkg" (expected $kExpectedAndroidPackageId).',
      );
    }
    if (versionName.isEmpty) {
      throw const FormatException('Invalid release version metadata.');
    }
    if (cert.isNotEmpty && !RegExp(r'^[a-f0-9]{64}$').hasMatch(cert)) {
      throw const FormatException('Invalid signing certificate SHA-256 format.');
    }

    // Parse optional multi-ABI artifacts map or list.
    final parsedArtifacts = <String, ApkArtifactMetadata>{};
    final rawArtifacts = json['artifacts'] ?? json['apks'];
    if (rawArtifacts is Map) {
      for (final entry in rawArtifacts.entries) {
        if (entry.value is! Map) {
          throw FormatException('Malformed artifact entry for ${entry.key}.');
        }
        final art = ApkArtifactMetadata.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
          fallbackAbi: entry.key.toString(),
          fallbackVersionCode: topVersionCode > 0 ? topVersionCode : null,
        );
        parsedArtifacts[art.abi] = art;
      }
    } else if (rawArtifacts is List) {
      for (final item in rawArtifacts) {
        if (item is! Map) {
          throw const FormatException('Malformed artifact list entry.');
        }
        final art = ApkArtifactMetadata.fromJson(
          Map<String, dynamic>.from(item),
          fallbackVersionCode: topVersionCode > 0 ? topVersionCode : null,
        );
        parsedArtifacts[art.abi] = art;
      }
    }

    // Parse legacy top-level APK fields if present, or fall back to primary artifact.
    ApkArtifactMetadata primaryArtifact;
    if (topApkUrl.isNotEmpty || topSha256Hex.isNotEmpty || parsedArtifacts.isEmpty) {
      if (topVersionCode <= 0) {
        throw const FormatException('Invalid release version metadata.');
      }
      if (!isTrustedApkUrl(topApkUrl)) {
        throw FormatException('Untrusted APK download URL: $topApkUrl');
      }
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(topSha256Hex)) {
        throw const FormatException('Missing or invalid APK SHA-256 digest.');
      }
      primaryArtifact = ApkArtifactMetadata(
        abi: kSupportedUpdateAbis.contains(topAbi) ? topAbi : 'universal',
        versionCode: topVersionCode,
        apkUrl: topApkUrl,
        sha256Hex: topSha256Hex,
        sizeBytes: topSizeBytes,
      );
      parsedArtifacts.putIfAbsent(primaryArtifact.abi, () => primaryArtifact);
    } else {
      primaryArtifact =
          parsedArtifacts['universal'] ?? parsedArtifacts.values.first;
    }

    return AppReleaseMetadata(
      packageId: pkg,
      versionName: versionName,
      versionCode: primaryArtifact.versionCode,
      apkUrl: primaryArtifact.apkUrl,
      sha256Hex: primaryArtifact.sha256Hex,
      sizeBytes: primaryArtifact.sizeBytes,
      changelog: changelog,
      signingCertSha256: cert,
      minAndroidSdk: minSdk,
      selectedAbi: primaryArtifact.abi,
      artifacts: Map.unmodifiable(parsedArtifacts),
    );
  }

  static bool isTrustedApkUrl(String apkUrl) {
    final parsed = Uri.tryParse(apkUrl);
    if (parsed == null || parsed.scheme.toLowerCase() != 'https') {
      return false;
    }
    return isTrustedHost(parsed.host);
  }

  static bool isTrustedHost(String host) {
    final lower = host.toLowerCase();
    return lower == 'aurlabs.online' ||
        lower.endsWith('.aurlabs.online') ||
        lower == 'github.com' ||
        lower == 'objects.githubusercontent.com' ||
        lower == 'release-assets.githubusercontent.com';
  }
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.updateAvailable,
    this.release,
    this.error,
  });

  final bool updateAvailable;
  final AppReleaseMetadata? release;
  final String? error;
}

/// Zero-dependency single-value sink for streaming [sha256.startChunkedConversion].
class _SingleDigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

/// Website-channel update checker, ABI selector, and streaming SHA-256 verifier.
///
/// Security guarantees:
/// - Never runs on store (`play`) builds.
/// - Rejects HTTP or untrusted domains (including across HTTP redirects).
/// - Verifies exact package ID, compatible architecture (Universal, ARM64,
///   ARMv7, x86_64), strictly higher versionCode against actual installed build,
///   matching signing certificate SHA-256, and streaming APK SHA-256 digest
///   before ever declaring "Ready to install".
/// - Never performs silent installation, never forces uninstall, and never
///   clears app data.
class AppUpdateService {
  AppUpdateService({
    http.Client? client,
    this.metadataUrl = kOfficialUpdateMetadataUrl,
    this.expectedSigningSha256 = kTrustedReleaseSigningSha256,
    this.channel = kDistributionChannel,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String metadataUrl;
  final String expectedSigningSha256;
  final String channel;

  bool get isWebsiteChannel => channel.toLowerCase() == 'website';

  /// Validates the manifest URL and checks whether a newer, compatible,
  /// trusted signed APK is available for the installed build.
  ///
  /// Fetches strictly public metadata with ZERO account token, journal data,
  /// device identifier, or analytics headers.
  Future<UpdateCheckResult> checkForUpdates({
    required int currentVersionCode,
    int? deviceAndroidSdk,
    String? installedSigningCertSha256,
    String? installedAbi,
    List<String> supportedAbis = const <String>[],
    String? installedPackageId,
  }) async {
    if (!isWebsiteChannel) {
      return const UpdateCheckResult(
        updateAvailable: false,
        error: 'Updates for store installations are managed by the app store.',
      );
    }

    final uri = Uri.tryParse(metadataUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.toLowerCase() != 'aurlabs.online') {
      return const UpdateCheckResult(
        updateAvailable: false,
        error: 'Update metadata URL must use trusted HTTPS on aurlabs.online.',
      );
    }

    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        return UpdateCheckResult(
          updateAvailable: false,
          error:
              'Update metadata is not published at $metadataUrl yet (HTTP ${response.statusCode}).',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const UpdateCheckResult(
          updateAvailable: false,
          error: 'Malformed update metadata payload.',
        );
      }

      final manifest = AppReleaseMetadata.fromJson(decoded);

      // Verify package ID against actual installed package when supplied
      final installedPkg = (installedPackageId ?? '').trim();
      if (installedPkg.isNotEmpty && manifest.packageId != installedPkg) {
        return UpdateCheckResult(
          updateAvailable: false,
          error:
              'Update rejected: manifest package "${manifest.packageId}" does not match installed package "$installedPkg".',
        );
      }

      // Compatibility check: reject releases requiring a newer Android SDK
      if (deviceAndroidSdk != null &&
          manifest.minAndroidSdk != null &&
          manifest.minAndroidSdk! > deviceAndroidSdk) {
        return UpdateCheckResult(
          updateAvailable: false,
          error:
              'Version ${manifest.versionName} requires Android API ${manifest.minAndroidSdk} (this device runs API $deviceAndroidSdk).',
        );
      }

      // Verify signing certificate fingerprint against pinned key AND/OR installed cert.
      // Fail closed when a required cert is known and manifest omits or mismatches it.
      final pinned =
          expectedSigningSha256.trim().toLowerCase().replaceAll(':', '');
      final installed = (installedSigningCertSha256 ?? '')
          .trim()
          .toLowerCase()
          .replaceAll(':', '');
      if (pinned.isNotEmpty &&
          installed.isNotEmpty &&
          pinned != installed) {
        return const UpdateCheckResult(
          updateAvailable: false,
          error:
              'Update rejected: installed signing certificate does not match trusted release signing identity.',
        );
      }
      final requiredCert = pinned.isNotEmpty ? pinned : installed;
      if (requiredCert.isNotEmpty) {
        if (manifest.signingCertSha256.isEmpty ||
            manifest.signingCertSha256 != requiredCert) {
          return const UpdateCheckResult(
            updateAvailable: false,
            error:
                'Update rejected: signing certificate fingerprint does not match installed Dear Diary signing identity.',
          );
        }
      }

      // Select compatible APK artifact (Universal, ARM64, ARMv7, or x86_64)
      // ensuring strictly increasing versionCode for in-place upgrade!
      final selection = manifest.selectCompatibleArtifact(
        installedVersionCode: currentVersionCode,
        installedAbi: installedAbi,
        supportedAbis: supportedAbis,
      );

      switch (selection.status) {
        case ArtifactSelectionStatus.compatibleUpgrade:
          return UpdateCheckResult(
            updateAvailable: true,
            release: selection.resolvedRelease,
          );
        case ArtifactSelectionStatus.upToDate:
          return UpdateCheckResult(
            updateAvailable: false,
            release: selection.resolvedRelease,
          );
        case ArtifactSelectionStatus.incompatibleArchitecture:
          return UpdateCheckResult(
            updateAvailable: false,
            error: selection.reason ??
                'No compatible APK architecture is available for this installation.',
          );
      }
    } on FormatException catch (e) {
      return UpdateCheckResult(
        updateAvailable: false,
        error: 'Update rejected: ${e.message}',
      );
    } catch (e) {
      return UpdateCheckResult(
        updateAvailable: false,
        error: 'Could not check for updates: $e',
      );
    }
  }

  /// Sends a streaming GET request while validating every redirect hop stays
  /// on HTTPS and a trusted host (max 5 hops).
  Future<http.StreamedResponse> _sendTrustedDownloadRequest(Uri initialUri) async {
    var currentUri = initialUri;
    for (var hop = 0; hop <= 5; hop++) {
      if (!AppReleaseMetadata.isTrustedApkUrl(currentUri.toString())) {
        throw FormatException('Untrusted APK download URL: $currentUri');
      }
      final req = http.Request('GET', currentUri)..followRedirects = false;
      final streamed =
          await _client.send(req).timeout(const Duration(seconds: 30));
      final code = streamed.statusCode;
      if (code == 301 || code == 302 || code == 303 || code == 307 || code == 308) {
        final location = streamed.headers['location'];
        // Drain/cancel redirect body stream cleanly before following next hop.
        await streamed.stream.drain<void>();
        if (location == null || location.trim().isEmpty) {
          throw HttpException('Redirect without Location header.', uri: currentUri);
        }
        currentUri = currentUri.resolve(location.trim());
        continue;
      }
      return streamed;
    }
    throw HttpException('Too many redirects while downloading APK.', uri: initialUri);
  }

  /// Downloads [release] using a true constant-memory streaming pipeline,
  /// computing SHA-256 incrementally while writing to disk (never buffering
  /// the entire APK in RAM). Verifies exact file size (if declared) and exact
  /// SHA-256 digest before atomically promoting `.part` -> `.apk`.
  /// Deletes partial/invalid files immediately on cancellation or any error.
  Future<File> downloadAndVerifyApk({
    required AppReleaseMetadata release,
    required void Function(double? progress) onProgress,
    required bool Function() isCancelled,
    Directory? targetDir,
  }) async {
    if (release.packageId != kExpectedAndroidPackageId) {
      throw FormatException(
        'Untrusted package ID "${release.packageId}".',
      );
    }
    if (!AppReleaseMetadata.isTrustedApkUrl(release.apkUrl)) {
      throw FormatException('Untrusted APK download URL: ${release.apkUrl}');
    }

    final uri = Uri.parse(release.apkUrl);
    final streamed = await _sendTrustedDownloadRequest(uri);
    if (streamed.statusCode != 200) {
      await streamed.stream.drain<void>();
      throw HttpException(
        'APK download failed (HTTP ${streamed.statusCode}).',
        uri: uri,
      );
    }

    final dir = targetDir ??
        Directory('${(await getTemporaryDirectory()).path}/updates');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final safeVer =
        release.versionName.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final safeAbi =
        release.selectedAbi.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final finalFile =
        File('${dir.path}/dear_diary_update_${safeVer}_$safeAbi.apk');
    final partFile = File('${finalFile.path}.part');

    if (await partFile.exists()) {
      await partFile.delete();
    }

    final fileSink = partFile.openWrite();
    final digestSink = _SingleDigestSink();
    final hashInput = sha256.startChunkedConversion(digestSink);
    final total = streamed.contentLength ??
        (release.sizeBytes > 0 ? release.sizeBytes : null);
    var received = 0;
    var sinkClosed = false;

    try {
      await for (final chunk in streamed.stream) {
        if (isCancelled()) {
          throw StateError('Download cancelled.');
        }
        if (chunk.isEmpty) continue;
        fileSink.add(chunk);
        hashInput.add(chunk);
        received += chunk.length;
        onProgress(
          total != null && total > 0 ? (received / total).clamp(0.0, 1.0) : null,
        );
      }

      hashInput.close();
      await fileSink.flush();
      await fileSink.close();
      sinkClosed = true;

      if (release.sizeBytes > 0 && received != release.sizeBytes) {
        throw FormatException(
          'Integrity verification failed: expected ${release.sizeBytes} bytes, received $received bytes.',
        );
      }

      final actualSha = digestSink.value?.toString().toLowerCase() ?? '';
      if (actualSha != release.sha256Hex.toLowerCase()) {
        throw const FormatException(
          'Integrity verification failed: downloaded APK checksum does not match manifest.',
        );
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      return await partFile.rename(finalFile.path);
    } catch (_) {
      if (!sinkClosed) {
        try {
          await fileSink.close();
        } catch (_) {}
      }
      for (final f in [partFile, finalFile]) {
        if (await f.exists()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
      rethrow;
    }
  }
}
