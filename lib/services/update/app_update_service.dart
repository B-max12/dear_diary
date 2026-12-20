import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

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

/// Verified release metadata returned from the trusted HTTPS manifest.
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

  Map<String, dynamic> toJson() => {
        'packageId': packageId,
        'versionName': versionName,
        'versionCode': versionCode,
        'apkUrl': apkUrl,
        'sha256': sha256Hex,
        'sizeBytes': sizeBytes,
        'changelog': changelog,
        'signingCertSha256': signingCertSha256,
        if (minAndroidSdk != null) 'minAndroidSdk': minAndroidSdk,
      };

  factory AppReleaseMetadata.fromJson(Map<String, dynamic> json) {
    final pkg = (json['packageId'] as String? ?? '').trim();
    final versionName = (json['versionName'] as String? ?? '').trim();
    final versionCode = (json['versionCode'] as num?)?.toInt() ?? 0;
    final apkUrl = (json['apkUrl'] as String? ?? '').trim();
    final sha256Hex = (json['sha256'] as String? ?? '').trim().toLowerCase();
    final sizeBytes = (json['sizeBytes'] as num?)?.toInt() ?? 0;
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
    if (versionName.isEmpty || versionCode <= 0) {
      throw const FormatException('Invalid release version metadata.');
    }
    final parsedApkUri = Uri.tryParse(apkUrl);
    if (parsedApkUri == null ||
        parsedApkUri.scheme != 'https' ||
        !_isTrustedHost(parsedApkUri.host)) {
      throw FormatException('Untrusted APK download URL: $apkUrl');
    }
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256Hex)) {
      throw const FormatException('Missing or invalid APK SHA-256 digest.');
    }
    if (cert.isNotEmpty && !RegExp(r'^[a-f0-9]{64}$').hasMatch(cert)) {
      throw const FormatException('Invalid signing certificate SHA-256 format.');
    }
    return AppReleaseMetadata(
      packageId: pkg,
      versionName: versionName,
      versionCode: versionCode,
      apkUrl: apkUrl,
      sha256Hex: sha256Hex,
      sizeBytes: sizeBytes,
      changelog: changelog,
      signingCertSha256: cert,
      minAndroidSdk: minSdk,
    );
  }

  static bool _isTrustedHost(String host) {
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

/// Website-channel manual update checker & verifier (Section 10).
///
/// Security guarantees:
/// - Never runs on store (`play`) builds.
/// - Never polls automatically without explicit user action.
/// - Rejects HTTP or untrusted domains.
/// - Verifies exact package ID, strictly higher versionCode, trusted signing
///   certificate SHA-256 (when pinned), and exact APK SHA-256 file digest
///   before ever declaring "Ready to install".
/// - Never performs silent installation or resets user data.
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
  /// trusted signed APK is available for [currentVersionCode].
  ///
  /// Fetches strictly public metadata with ZERO account token, journal data,
  /// device identifier, or analytics headers.
  Future<UpdateCheckResult> checkForUpdates({
    required int currentVersionCode,
    int? deviceAndroidSdk,
    String? installedSigningCertSha256,
  }) async {
    if (!isWebsiteChannel) {
      return const UpdateCheckResult(
        updateAvailable: false,
        error: 'Updates for store installations are managed by the app store.',
      );
    }

    final uri = Uri.tryParse(metadataUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.toLowerCase() != 'aurlabs.online') {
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

      final release = AppReleaseMetadata.fromJson(decoded);

      // Compatibility check: reject releases requiring a newer Android SDK
      if (deviceAndroidSdk != null &&
          release.minAndroidSdk != null &&
          release.minAndroidSdk! > deviceAndroidSdk) {
        return UpdateCheckResult(
          updateAvailable: false,
          error:
              'Version ${release.versionName} requires Android API ${release.minAndroidSdk} (this device runs API $deviceAndroidSdk).',
        );
      }

      // Verify signing certificate fingerprint against pinned key OR installed app cert
      final pinned = expectedSigningSha256.trim().toLowerCase().replaceAll(':', '');
      final installed = (installedSigningCertSha256 ?? '')
          .trim()
          .toLowerCase()
          .replaceAll(':', '');
      final requiredCert = pinned.isNotEmpty ? pinned : installed;
      if (requiredCert.isNotEmpty) {
        if (release.signingCertSha256 != requiredCert) {
          return const UpdateCheckResult(
            updateAvailable: false,
            error:
                'Update rejected: signing certificate fingerprint does not match installed Dear Diary signing identity.',
          );
        }
      }

      if (release.versionCode <= currentVersionCode) {
        return UpdateCheckResult(
          updateAvailable: false,
          release: release,
        );
      }

      return UpdateCheckResult(
        updateAvailable: true,
        release: release,
      );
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

  /// Downloads [release] to a temporary cache file with progress & cancellation,
  /// verifies its exact SHA-256 digest, and returns the verified APK file path
  /// ONLY after integrity passes. Deletes invalid/partial files immediately.
  Future<File> downloadAndVerifyApk({
    required AppReleaseMetadata release,
    required void Function(double? progress) onProgress,
    required bool Function() isCancelled,
    Directory? targetDir,
  }) async {
    final uri = Uri.parse(release.apkUrl);
    final req = http.Request('GET', uri);
    final streamed = await _client.send(req).timeout(const Duration(seconds: 30));
    if (streamed.statusCode != 200) {
      throw HttpException(
        'APK download failed (HTTP ${streamed.statusCode}).',
        uri: uri,
      );
    }

    final dir = targetDir ?? await getTemporaryDirectory();
    final safeVer = release.versionName.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final file = File('${dir.path}/dear_diary_update_$safeVer.apk');
    final sink = file.openWrite();
    final chunks = <int>[];
    final total = streamed.contentLength ?? (release.sizeBytes > 0 ? release.sizeBytes : null);
    var received = 0;

    try {
      await for (final chunk in streamed.stream) {
        if (isCancelled()) {
          await sink.close();
          if (await file.exists()) await file.delete();
          throw StateError('Download cancelled.');
        }
        sink.add(chunk);
        chunks.addAll(chunk);
        received += chunk.length;
        onProgress(total != null && total > 0 ? (received / total).clamp(0.0, 1.0) : null);
      }
      await sink.flush();
      await sink.close();

      // Verify exact SHA-256 integrity BEFORE returning "Ready to install"
      final actualSha = sha256.convert(chunks).toString().toLowerCase();
      if (actualSha != release.sha256Hex.toLowerCase()) {
        if (await file.exists()) await file.delete();
        throw const FormatException(
          'Integrity verification failed: downloaded APK checksum does not match manifest.',
        );
      }
      return file;
    } catch (e) {
      await sink.close();
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }
}
