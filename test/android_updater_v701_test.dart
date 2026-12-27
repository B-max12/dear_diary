import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/services/update/app_update_service.dart';
import 'package:dear_diary/services/update/website_update_coordinator.dart';

const _trustedCert =
    '2630e9f89c2397a77bc1b74270776be016559c183b675a905d83dc6bc6393635';

class _MultiChunkStreamingClient extends http.BaseClient {
  _MultiChunkStreamingClient({
    required this.handler,
  });

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
      handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

class _StubInstaller implements WebsiteApkInstaller {
  _StubInstaller({required this.info, this.cacheDir});

  InstalledAndroidAppInfo info;
  Directory? cacheDir;
  ApkInstallOutcome nextOutcome = ApkInstallOutcome.launchedConfirmation;
  final List<AppReleaseMetadata> installRequests = [];

  @override
  Future<InstalledAndroidAppInfo?> getInstalledAppInfo() async => info;

  @override
  Future<String?> getInstalledSigningCertSha256() async =>
      info.signingCertSha256;

  @override
  Future<Directory?> getUpdateCacheDirectory() async => cacheDir;

  @override
  String? get lastInstallError => null;

  @override
  Future<ApkInstallOutcome> requestExplicitInstall({
    required File verifiedApk,
    required AppReleaseMetadata metadata,
  }) async {
    installRequests.add(metadata);
    return nextOutcome;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> buildMultiAbiManifest({
    String versionName = '7.0.1',
    int baseCode = 17,
    String signingCert = _trustedCert,
    String shaUniv =
        '1111111111111111111111111111111111111111111111111111111111111111',
    String shaArm64 =
        '2222222222222222222222222222222222222222222222222222222222222222',
    String shaArmv7 =
        '3333333333333333333333333333333333333333333333333333333333333333',
    String shaX64 =
        '4444444444444444444444444444444444444444444444444444444444444444',
    int sizeBytes = 4096,
  }) =>
      {
        'packageId': kExpectedAndroidPackageId,
        'versionName': versionName,
        'versionCode': baseCode,
        'apkUrl':
            'https://github.com/B-max12/dear_diary/releases/download/v$versionName/dear-diary-v$versionName-android-universal.apk',
        'sha256': shaUniv,
        'sizeBytes': sizeBytes,
        'signingCertSha256': signingCert,
        'minAndroidSdk': 26,
        'changelog': 'v$versionName updater hardening',
        'artifacts': {
          'universal': {
            'abi': 'universal',
            'versionCode': baseCode,
            'apkUrl':
                'https://github.com/B-max12/dear_diary/releases/download/v$versionName/dear-diary-v$versionName-android-universal.apk',
            'sha256': shaUniv,
            'sizeBytes': sizeBytes,
          },
          'arm64-v8a': {
            'abi': 'arm64-v8a',
            'versionCode': 2000 + baseCode,
            'apkUrl':
                'https://github.com/B-max12/dear_diary/releases/download/v$versionName/dear-diary-v$versionName-android-arm64-v8a.apk',
            'sha256': shaArm64,
            'sizeBytes': sizeBytes,
          },
          'armeabi-v7a': {
            'abi': 'armeabi-v7a',
            'versionCode': 1000 + baseCode,
            'apkUrl':
                'https://github.com/B-max12/dear_diary/releases/download/v$versionName/dear-diary-v$versionName-android-armeabi-v7a.apk',
            'sha256': shaArmv7,
            'sizeBytes': sizeBytes,
          },
          'x86_64': {
            'abi': 'x86_64',
            'versionCode': 4000 + baseCode,
            'apkUrl':
                'https://github.com/B-max12/dear_diary/releases/download/v$versionName/dear-diary-v$versionName-android-x86_64.apk',
            'sha256': shaX64,
            'sizeBytes': sizeBytes,
          },
        },
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v7.0.1 — Native Android MethodChannel Contract', () {
    const channel = MethodChannel('com.yourname.deardiary/website_updater');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('PlatformWebsiteApkInstaller reads actual versionCode, ABI, cert, cache dir and maps all install outcomes', () async {
      final tempDir = await Directory.systemTemp.createTemp('dd_chan_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final dummyApk = File('${tempDir.path}/verified.apk')
        ..writeAsBytesSync([1, 2, 3, 4]);

      final recordedCalls = <MethodCall>[];
      var nativeLaunchOutcome = 'launched';

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        recordedCalls.add(call);
        return switch (call.method) {
          'getInstalledAppInfo' => {
              'packageId': kExpectedAndroidPackageId,
              'versionName': '7.0.0',
              'versionCode': 2016,
              'signingCertSha256': _trustedCert.toUpperCase(),
              'installedAbi': 'arm64-v8a',
              'supportedAbis': ['arm64-v8a', 'armeabi-v7a'],
              'sdkInt': 35,
            },
          'getInstalledSigningSha256' =>
            '26:30:E9:F8:9C:23:97:A7:7B:C1:B7:42:70:77:6B:E0:16:55:9C:18:3B:67:5A:90:5D:83:DC:6B:C6:39:36:35',
          'getUpdateCacheDir' => tempDir.path,
          'launchApkInstaller' => nativeLaunchOutcome,
          _ => null,
        };
      });

      const installer = PlatformWebsiteApkInstaller(isAndroidOverride: true);

      final info = await installer.getInstalledAppInfo();
      expect(info, isNotNull);
      expect(info!.packageId, kExpectedAndroidPackageId);
      expect(info.versionCode, 2016);
      expect(info.installedAbi, 'arm64-v8a');
      expect(info.supportedAbis, ['arm64-v8a', 'armeabi-v7a']);
      expect(info.sdkInt, 35);
      expect(info.signingCertSha256, _trustedCert);

      expect(await installer.getInstalledSigningCertSha256(), _trustedCert);
      final cacheDir = await installer.getUpdateCacheDirectory();
      expect(cacheDir?.path, tempDir.path);

      final meta = AppReleaseMetadata.fromJson(buildMultiAbiManifest())
          .selectCompatibleArtifact(
            installedVersionCode: 2016,
            installedAbi: 'arm64-v8a',
            supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
          )
          .resolvedRelease!;

      final cases = <String, ApkInstallOutcome>{
        'launched': ApkInstallOutcome.launchedConfirmation,
        'permission_denied': ApkInstallOutcome.permissionDenied,
        'signature_mismatch': ApkInstallOutcome.signatureMismatch,
        'package_mismatch': ApkInstallOutcome.packageMismatch,
        'downgrade_blocked': ApkInstallOutcome.downgradeBlocked,
        'abi_mismatch': ApkInstallOutcome.abiMismatch,
        'invalid_apk': ApkInstallOutcome.invalidApk,
        'cancelled': ApkInstallOutcome.cancelled,
      };
      for (final entry in cases.entries) {
        nativeLaunchOutcome = entry.key;
        final res = await installer.requestExplicitInstall(
          verifiedApk: dummyApk,
          metadata: meta,
        );
        expect(res, entry.value, reason: 'Mapping failed for ${entry.key}');
      }

      final lastLaunch = recordedCalls
          .lastWhere((c) => c.method == 'launchApkInstaller')
          .arguments as Map;
      expect(lastLaunch['filePath'], dummyApk.path);
      expect(lastLaunch['packageId'], kExpectedAndroidPackageId);
      expect(lastLaunch['expectedSigningSha256'], _trustedCert);
      expect(lastLaunch['minVersionCode'], 2017);
    });
  });

  group('v7.0.1 — Multi-ABI Architecture & Actual VersionCode Selection', () {
    test('selects exact compatible upgrade across Universal, ARM64, ARMv7, and x86_64', () async {
      final manifest = AppReleaseMetadata.fromJson(buildMultiAbiManifest());

      // 1. Universal v7.0.0 (16) -> Universal v7.0.1 (17)
      final univSel = manifest.selectCompatibleArtifact(
        installedVersionCode: 16,
        installedAbi: 'universal',
        supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
      );
      expect(univSel.status, ArtifactSelectionStatus.compatibleUpgrade);
      expect(univSel.resolvedRelease!.selectedAbi, 'universal');
      expect(univSel.resolvedRelease!.versionCode, 17);

      // 2. Split ARM64 v7.0.0 (2016) -> Split ARM64 v7.0.1 (2017), NEVER Universal (17)!
      final arm64Sel = manifest.selectCompatibleArtifact(
        installedVersionCode: 2016,
        installedAbi: 'arm64-v8a',
        supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
      );
      expect(arm64Sel.status, ArtifactSelectionStatus.compatibleUpgrade);
      expect(arm64Sel.resolvedRelease!.selectedAbi, 'arm64-v8a');
      expect(arm64Sel.resolvedRelease!.versionCode, 2017);

      // 3. Split ARMv7 v7.0.0 (1016) -> Split ARMv7 v7.0.1 (1017)
      final armv7Sel = manifest.selectCompatibleArtifact(
        installedVersionCode: 1016,
        installedAbi: 'armeabi-v7a',
        supportedAbis: const ['armeabi-v7a'],
      );
      expect(armv7Sel.status, ArtifactSelectionStatus.compatibleUpgrade);
      expect(armv7Sel.resolvedRelease!.selectedAbi, 'armeabi-v7a');
      expect(armv7Sel.resolvedRelease!.versionCode, 1017);

      // 4. Split x86_64 v7.0.0 (4016) -> Split x86_64 v7.0.1 (4017)
      final x64Sel = manifest.selectCompatibleArtifact(
        installedVersionCode: 4016,
        installedAbi: 'x86_64',
        supportedAbis: const ['x86_64'],
      );
      expect(x64Sel.status, ArtifactSelectionStatus.compatibleUpgrade);
      expect(x64Sel.resolvedRelease!.selectedAbi, 'x86_64');
      expect(x64Sel.resolvedRelease!.versionCode, 4017);

      // 5. Already on ARM64 v7.0.1 (2017) -> upToDate
      final upToDateSel = manifest.selectCompatibleArtifact(
        installedVersionCode: 2017,
        installedAbi: 'arm64-v8a',
        supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
      );
      expect(upToDateSel.status, ArtifactSelectionStatus.upToDate);

      // 6. Split ARM64 v7.0.0 (2016) against universal-only v7.0.1 (17) ->
      //    blocks downgrade cleanly as incompatibleArchitecture (NEVER forces uninstall)
      final universalOnly = AppReleaseMetadata.fromJson({
        'packageId': kExpectedAndroidPackageId,
        'versionName': '7.0.1',
        'versionCode': 17,
        'apkUrl':
            'https://github.com/B-max12/dear_diary/releases/download/v7.0.1/dear-diary-v7.0.1-android-universal.apk',
        'sha256':
            '1111111111111111111111111111111111111111111111111111111111111111',
        'sizeBytes': 4096,
        'signingCertSha256': _trustedCert,
        'changelog': 'Universal only',
      });
      final blockedSplit = universalOnly.selectCompatibleArtifact(
        installedVersionCode: 2016,
        installedAbi: 'arm64-v8a',
        supportedAbis: const ['arm64-v8a'],
      );
      expect(
        blockedSplit.status,
        ArtifactSelectionStatus.incompatibleArchitecture,
      );
    });

    test('fails closed when manifest omits signingCertSha256 or mismatches installed packageId', () async {
      final missingCertClient = MockClient((_) async => http.Response(
            jsonEncode(buildMultiAbiManifest(signingCert: '')),
            200,
          ));
      final missingCertRes = await AppUpdateService(
        client: missingCertClient,
        expectedSigningSha256: _trustedCert,
      ).checkForUpdates(
        currentVersionCode: 16,
        installedSigningCertSha256: _trustedCert,
        installedAbi: 'universal',
      );
      expect(missingCertRes.updateAvailable, isFalse);
      expect(missingCertRes.error, contains('signing certificate'));

      final validClient = MockClient((_) async => http.Response(
            jsonEncode(buildMultiAbiManifest()),
            200,
          ));
      final wrongInstalledPkgRes = await AppUpdateService(
        client: validClient,
        expectedSigningSha256: _trustedCert,
      ).checkForUpdates(
        currentVersionCode: 16,
        installedSigningCertSha256: _trustedCert,
        installedPackageId: 'com.other.diary',
      );
      expect(wrongInstalledPkgRes.updateAvailable, isFalse);
      expect(wrongInstalledPkgRes.error, contains('does not match installed package'));
    });
  });

  group('v7.0.1 — Streaming SHA-256 Download, Redirect Trust & Coordinator Integration', () {
    test('streams multi-chunk payload with O(1) incremental SHA-256, validates trusted HTTPS redirect, and rejects untrusted redirects', () async {
      final tempDir = await Directory.systemTemp.createTemp('dd_stream_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      // Build a 2 MB synthetic APK payload streamed in 32 x 64 KB chunks
      final chunkTemplate = Uint8List.fromList(
        List<int>.generate(65536, (i) => (i * 31 + 7) & 0xFF),
      );
      const chunkCount = 32;
      final totalBytes = chunkTemplate.length * chunkCount;
      final expectedDigest = (() {
        final builder = BytesBuilder(copy: false);
        for (var i = 0; i < chunkCount; i++) {
          builder.add(chunkTemplate);
        }
        return sha256.convert(builder.takeBytes()).toString();
      })();

      final client = _MultiChunkStreamingClient(handler: (req) async {
        if (req.url.host == 'github.com') {
          return http.StreamedResponse(
            const Stream<List<int>>.empty(),
            302,
            headers: const {
              'location':
                  'https://objects.githubusercontent.com/dear-diary/v7.0.1-arm64.apk',
            },
          );
        }
        if (req.url.host == 'objects.githubusercontent.com') {
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable(
              List<List<int>>.filled(chunkCount, chunkTemplate),
            ),
            200,
            contentLength: totalBytes,
          );
        }
        return http.StreamedResponse(const Stream<List<int>>.empty(), 404);
      });

      final service = AppUpdateService(
        client: client,
        expectedSigningSha256: _trustedCert,
      );
      final release = AppReleaseMetadata.fromJson(
        buildMultiAbiManifest(shaArm64: expectedDigest, sizeBytes: totalBytes),
      )
          .selectCompatibleArtifact(
            installedVersionCode: 2016,
            installedAbi: 'arm64-v8a',
            supportedAbis: const ['arm64-v8a'],
          )
          .resolvedRelease!;

      final progressPoints = <double>[];
      final verifiedFile = await service.downloadAndVerifyApk(
        release: release,
        targetDir: tempDir,
        onProgress: (p) {
          if (p != null) progressPoints.add(p);
        },
        isCancelled: () => false,
      );

      expect(await verifiedFile.exists(), isTrue);
      expect(await verifiedFile.length(), totalBytes);
      expect(progressPoints.length, chunkCount);
      expect(progressPoints.last, closeTo(1.0, 0.0001));
      expect(await File('${verifiedFile.path}.part').exists(), isFalse);

      // Untrusted redirect must be blocked immediately
      final evilRedirectClient = _MultiChunkStreamingClient(handler: (req) async {
        return http.StreamedResponse(
          const Stream<List<int>>.empty(),
          302,
          headers: const {'location': 'https://evil.example.com/trojan.apk'},
        );
      });
      await expectLater(
        () => AppUpdateService(client: evilRedirectClient).downloadAndVerifyApk(
          release: release,
          targetDir: tempDir,
          onProgress: (_) {},
          isCancelled: () => false,
        ),
        throwsA(isA<FormatException>()),
      );

      // Cancellation mid-stream must remove .part cleanly
      var chunksSeen = 0;
      await expectLater(
        () => service.downloadAndVerifyApk(
          release: release,
          targetDir: tempDir,
          onProgress: (_) => chunksSeen++,
          isCancelled: () => chunksSeen >= 3,
        ),
        throwsA(isA<StateError>()),
      );
      final leftovers = tempDir.listSync().where((e) => e.path.endsWith('.part'));
      expect(leftovers, isEmpty);
    });

    test('WebsiteUpdateCoordinator uses actual installed versionCode & ABI from native installer', () async {
      final tempDir = await Directory.systemTemp.createTemp('dd_coord_abi_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final arm64Bytes = utf8.encode('SIGNED_ARM64_V701_PAYLOAD');
      final arm64Sha = sha256.convert(arm64Bytes).toString();
      final manifest = buildMultiAbiManifest(
        shaArm64: arm64Sha,
        sizeBytes: arm64Bytes.length,
      );

      final client = MockClient((req) async {
        if (req.url.path.endsWith('release.json')) {
          return http.Response(jsonEncode(manifest), 200);
        }
        expect(req.url.path, contains('arm64-v8a'));
        return http.Response.bytes(arm64Bytes, 200);
      });

      final installer = _StubInstaller(
        cacheDir: tempDir,
        info: const InstalledAndroidAppInfo(
          packageId: kExpectedAndroidPackageId,
          versionName: '7.0.0',
          versionCode: 2016, // Split ARM64 code (> AppConstants.appVersionCode!)
          signingCertSha256: _trustedCert,
          installedAbi: 'arm64-v8a',
          supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
          sdkInt: 35,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          websiteUpdateProvider.overrideWith(
            () => WebsiteUpdateCoordinator(
              updateService: AppUpdateService(
                client: client,
                expectedSigningSha256: _trustedCert,
              ),
              installer: installer,
              isNetworkAvailable: () async => true,
              channel: 'website',
              isDebugBuild: false,
              // Even if static constant is 16, native 2016 takes precedence!
              currentVersionCode: 16,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final coord = container.read(websiteUpdateProvider.notifier);
      await coord.hydrate();
      await coord.checkManually();

      final st = container.read(websiteUpdateProvider);
      expect(st.availableRelease, isNotNull);
      expect(st.availableRelease!.selectedAbi, 'arm64-v8a');
      expect(st.availableRelease!.versionCode, 2017);

      final file = await coord.downloadAvailableRelease();
      expect(file, isNotNull);
      expect(file!.parent.path, tempDir.path);

      final outcome = await coord.launchVerifiedInstall();
      expect(outcome, ApkInstallOutcome.launchedConfirmation);
      expect(installer.installRequests.single.versionCode, 2017);
    });

    test('verifiedApkPath persists across Android 11+ permission restart and launch_failed surfaces real detail', () async {
      final tempDir = await Directory.systemTemp.createTemp('dd_restart_apk_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final arm64Bytes = utf8.encode('SIGNED_ARM64_RESTART_PAYLOAD');
      final arm64Sha = sha256.convert(arm64Bytes).toString();
      final manifest = buildMultiAbiManifest(
        shaArm64: arm64Sha,
        sizeBytes: arm64Bytes.length,
      );

      final client = MockClient((req) async {
        if (req.url.path.endsWith('release.json')) {
          return http.Response(jsonEncode(manifest), 200);
        }
        return http.Response.bytes(arm64Bytes, 200);
      });

      final installer = _StubInstaller(
        cacheDir: tempDir,
        info: const InstalledAndroidAppInfo(
          packageId: kExpectedAndroidPackageId,
          versionName: '7.0.0',
          versionCode: 2016,
          signingCertSha256: _trustedCert,
          installedAbi: 'arm64-v8a',
          supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
          sdkInt: 35,
        ),
      );

      ProviderContainer makeContainer() => ProviderContainer(
            overrides: [
              websiteUpdateProvider.overrideWith(
                () => WebsiteUpdateCoordinator(
                  updateService: AppUpdateService(
                    client: client,
                    expectedSigningSha256: _trustedCert,
                  ),
                  installer: installer,
                  isNetworkAvailable: () async => true,
                  channel: 'website',
                  isDebugBuild: false,
                  currentVersionCode: 16,
                ),
              ),
            ],
          );

      // Process 1: check, download, hit permission_denied (Android restarts process after toggle)
      final c1 = makeContainer();
      final n1 = c1.read(websiteUpdateProvider.notifier);
      await n1.hydrate();
      await n1.checkManually();
      final downloaded = await n1.downloadAvailableRelease();
      expect(downloaded, isNotNull);
      installer.nextOutcome = ApkInstallOutcome.permissionDenied;
      expect(await n1.launchVerifiedInstall(), ApkInstallOutcome.permissionDenied);
      c1.dispose();

      // Process 2 (after Android 11+ restart): hydrate restores verifiedApkPath with ZERO re-download!
      final c2 = makeContainer();
      addTearDown(c2.dispose);
      final n2 = c2.read(websiteUpdateProvider.notifier);
      await n2.hydrate();
      expect(c2.read(websiteUpdateProvider).verifiedApkPath, downloaded!.path);
      expect(c2.read(websiteUpdateProvider).statusMessage, contains('Ready to install'));

      // Native launch_failed must surface diagnostic error (never swallowed as unsupportedPlatform)
      const updaterChannel =
          MethodChannel('com.yourname.deardiary/website_updater');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(updaterChannel, (call) async {
        if (call.method == 'launchApkInstaller') {
          return 'launch_failed:ActivityNotFoundException: No PackageInstaller';
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(updaterChannel, null);
      });
      const platformInstaller = PlatformWebsiteApkInstaller(isAndroidOverride: true);
      final failOutcome = await platformInstaller.requestExplicitInstall(
        verifiedApk: downloaded,
        metadata: c2.read(websiteUpdateProvider).availableRelease!,
      );
      expect(failOutcome, ApkInstallOutcome.launchFailed);
      expect(platformInstaller.lastInstallError, contains('ActivityNotFoundException'));
    });
  });

  group('v7.0.1 — Production Signing & Safety Source Guardrails', () {
    test('Gradle & release workflow never fall back to debug signing, and native updater never uninstalls or clears app data', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(
        gradle,
        isNot(contains('initWith(signingConfigs.getByName("debug"))')),
        reason: 'Production release builds must NEVER silently fall back to debug signing',
      );
      expect(gradle, contains('GradleException'));

      final releaseYml = File('.github/workflows/release.yml').readAsStringSync();
      expect(releaseYml, isNot(contains('using default runner debug keystore')));
      expect(releaseYml, contains('ANDROID_KEYSTORE_BASE64'));
      expect(releaseYml, contains('exit 1'));
      expect(releaseYml, contains('RELEASE_SIGNING_SHA256'));

      final kotlin = File(
        'android/app/src/main/kotlin/com/yourname/deardiary/WebsiteUpdaterPlugin.kt',
      ).readAsStringSync();
      expect(kotlin, isNot(contains('ACTION_DELETE')));
      expect(kotlin, isNot(contains('ACTION_UNINSTALL_PACKAGE')));
      expect(kotlin, isNot(contains('clearApplicationUserData')));
      expect(kotlin, contains('getInstalledAppInfo'));
      expect(kotlin, contains('getInstalledSigningSha256'));
      expect(kotlin, contains('launchApkInstaller'));
      expect(kotlin, contains('ACTION_INSTALL_PACKAGE'));
      expect(kotlin, contains('ClipData.newRawUri'));
      expect(kotlin, contains('grantUriPermission'));
      expect(kotlin, contains('ioExecutor.execute'));

      final manifestXml =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifestXml, contains('REQUEST_INSTALL_PACKAGES'));
      expect(manifestXml, contains('.UpdaterFileProvider'));
      expect(manifestXml, contains('updater.fileprovider'));
      expect(manifestXml, contains('application/vnd.android.package-archive'));
      expect(manifestXml, contains('android.intent.action.INSTALL_PACKAGE'));
    });
  });
}
