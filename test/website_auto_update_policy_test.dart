import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/services/update/app_update_service.dart';
import 'package:dear_diary/services/update/website_update_coordinator.dart';

class _FakeScheduler implements WebsiteUpdateScheduler {
  int scheduleCount = 0;
  int cancelCount = 0;
  String? activeTaskId;
  Duration? lastInterval;

  @override
  Future<void> scheduleUniqueNetworkConstrained({
    required String uniqueTaskId,
    required Duration minInterval,
  }) async {
    scheduleCount++;
    activeTaskId = uniqueTaskId;
    lastInterval = minInterval;
  }

  @override
  Future<void> cancelUnique(String uniqueTaskId) async {
    cancelCount++;
    if (activeTaskId == uniqueTaskId) {
      activeTaskId = null;
    }
  }
}

class _FakeInstaller implements WebsiteApkInstaller {
  _FakeInstaller({
    this.installedCert =
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
  });

  String? installedCert;
  ApkInstallOutcome nextOutcome = ApkInstallOutcome.launchedConfirmation;
  int installCalls = 0;

  @override
  Future<String?> getInstalledSigningCertSha256() async => installedCert;

  @override
  Future<InstalledAndroidAppInfo?> getInstalledAppInfo() async => null;

  @override
  Future<Directory?> getUpdateCacheDirectory() async => null;

  @override
  String? get lastInstallError => null;

  @override
  Future<ApkInstallOutcome> requestExplicitInstall({
    required File verifiedApk,
    required AppReleaseMetadata metadata,
  }) async {
    installCalls++;
    return nextOutcome;
  }
}

void main() {
  const trustedCert =
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  final fakeApkBytes = utf8.encode('PK_FAKE_SIGNED_DEAR_DIARY_APK_CONTENT_v7');
  final fakeApkSha = sha256.convert(fakeApkBytes).toString();

  Map<String, dynamic> validManifest({
    int versionCode = 12,
    String versionName = '7.0.0',
    String signingCert = trustedCert,
    int? minAndroidSdk,
    String? sha,
  }) =>
      {
        'packageId': kExpectedAndroidPackageId,
        'versionName': versionName,
        'versionCode': versionCode,
        'apkUrl': 'https://aurlabs.online/dear-diary/dear_diary_$versionName.apk',
        'sha256': sha ?? fakeApkSha,
        'sizeBytes': fakeApkBytes.length,
        'changelog': 'Sanctuary themes, BunBun Study Buddy, and 75% Jar crown.',
        'signingCertSha256': signingCert,
        if (minAndroidSdk != null) 'minAndroidSdk': minAndroidSdk,
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Section 10 — Automatic 24-Hour Website Update Policy', () {
    test('fake clock 24h interval, single-flight dedup, public-only headers, and zero automatic APK download', () async {
      var nowUtc = DateTime.utc(2026, 12, 20, 8, 0);
      var metadataHits = 0;
      var apkHits = 0;
      http.Request? lastMetadataRequest;

      final client = MockClient((req) async {
        if (req.url.path.endsWith('release.json')) {
          metadataHits++;
          lastMetadataRequest = req;
          // Slight async delay so simultaneous calls truly overlap in flight
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return http.Response(jsonEncode(validManifest()), 200);
        }
        apkHits++;
        return http.Response.bytes(fakeApkBytes, 200);
      });

      final scheduler = _FakeScheduler();
      final installer = _FakeInstaller(installedCert: trustedCert);
      final service = AppUpdateService(
        client: client,
        channel: 'website',
        expectedSigningSha256: trustedCert,
      );

      final container = ProviderContainer(
        overrides: [
          websiteUpdateProvider.overrideWith(
            () => WebsiteUpdateCoordinator(
              updateService: service,
              scheduler: scheduler,
              installer: installer,
              clock: () => nowUtc,
              isNetworkAvailable: () async => true,
              channel: 'website',
              isDebugBuild: false,
              currentVersionCode: 11,
              deviceAndroidSdk: 34,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final coord = container.read(websiteUpdateProvider.notifier);
      await coord.hydrate();

      // Default ON for official website release channel + unique 24h task scheduled
      expect(container.read(websiteUpdateProvider).autoCheckEnabled, isTrue);
      expect(scheduler.activeTaskId, kWebsiteUpdateUniqueTaskId);
      expect(scheduler.lastInterval, const Duration(hours: 24));

      // Simultaneous triggers deduplicate into ONE HTTP request
      await Future.wait([
        coord.runAutomaticCheckIfDue(),
        coord.runAutomaticCheckIfDue(),
        coord.runAutomaticCheckIfDue(),
      ]);
      expect(metadataHits, 1);
      expect(apkHits, 0, reason: 'MUST NEVER download APK automatically');

      // Strictly public request: no Authorization, Cookie, or device identifier
      expect(lastMetadataRequest?.headers.containsKey('Authorization'), isFalse);
      expect(lastMetadataRequest?.headers.containsKey('Cookie'), isFalse);
      expect(lastMetadataRequest?.url.queryParameters, isEmpty);

      final s1 = container.read(websiteUpdateProvider);
      expect(s1.availableRelease?.versionName, '7.0.0');
      expect(s1.lastAttemptAtUtc, nowUtc);
      expect(s1.lastSuccessfulCheckAtUtc, nowUtc);
      expect(s1.shouldShowNoticeAt(nowUtc), isTrue);

      // 23h 59m later -> still inside 24h minimum interval -> ZERO requests!
      nowUtc = nowUtc.add(const Duration(hours: 23, minutes: 59));
      await coord.runAutomaticCheckIfDue();
      expect(metadataHits, 1);

      // Dismiss current notice -> suppressed until next daily check!
      await coord.dismissCurrentNotice();
      expect(container.read(websiteUpdateProvider).shouldShowNoticeAt(nowUtc), isFalse);

      // Advance past 24h from dismissal & last check -> runs next daily check & re-enables notice
      nowUtc = nowUtc.add(const Duration(hours: 24, minutes: 2));
      await coord.runAutomaticCheckIfDue();
      expect(metadataHits, 2);
      expect(container.read(websiteUpdateProvider).shouldShowNoticeAt(nowUtc), isTrue);
      expect(apkHits, 0);
    });

    test('offline recovery, separate attempt vs success timestamps, opt-out, and reboot rehydration', () async {
      var nowUtc = DateTime.utc(2026, 12, 20, 9, 0);
      var online = false;
      var failServer = false;
      var hits = 0;

      final client = MockClient((req) async {
        hits++;
        if (failServer) return http.Response('Service Unavailable', 503);
        return http.Response(jsonEncode(validManifest(versionCode: 11)), 200);
      });

      final scheduler = _FakeScheduler();
      final installer = _FakeInstaller(installedCert: trustedCert);

      ProviderContainer buildContainer() => ProviderContainer(
            overrides: [
              websiteUpdateProvider.overrideWith(
                () => WebsiteUpdateCoordinator(
                  updateService: AppUpdateService(
                    client: client,
                    channel: 'website',
                    expectedSigningSha256: trustedCert,
                  ),
                  scheduler: scheduler,
                  installer: installer,
                  clock: () => nowUtc,
                  isNetworkAvailable: () async => online,
                  channel: 'website',
                  isDebugBuild: false,
                  currentVersionCode: 11,
                ),
              ),
            ],
          );

      final c1 = buildContainer();
      final n1 = c1.read(websiteUpdateProvider.notifier);
      await n1.hydrate();

      // Offline: ZERO network calls, does NOT burn 24h cooldown
      await n1.runAutomaticCheckIfDue();
      expect(hits, 0);

      // Comes online -> immediate offline recovery!
      online = true;
      await n1.runAutomaticCheckIfDue();
      expect(hits, 1);
      final firstSuccess = nowUtc;
      expect(c1.read(websiteUpdateProvider).lastSuccessfulCheckAtUtc, firstSuccess);
      expect(c1.read(websiteUpdateProvider).availableRelease, isNull); // no new release

      // Next day: server returns 503 -> lastAttemptAtUtc updates, lastSuccessfulCheckAtUtc preserved!
      nowUtc = nowUtc.add(const Duration(hours: 25));
      failServer = true;
      await n1.runAutomaticCheckIfDue();
      expect(hits, 2);
      expect(c1.read(websiteUpdateProvider).lastAttemptAtUtc, nowUtc);
      expect(c1.read(websiteUpdateProvider).lastSuccessfulCheckAtUtc, firstSuccess);

      // Opt-out cancels scheduled work & prevents foreground auto checks
      await n1.setAutoCheckEnabled(false);
      expect(scheduler.cancelCount, greaterThanOrEqualTo(1));
      expect(scheduler.activeTaskId, isNull);

      nowUtc = nowUtc.add(const Duration(hours: 30));
      failServer = false;
      await n1.runAutomaticCheckIfDue();
      expect(hits, 2, reason: 'Opted-out automatic check must not hit network');

      // Manual check remains available on demand!
      await n1.checkManually();
      expect(hits, 3);
      c1.dispose();

      // Simulated reboot -> new container rehydrates persisted opt-out & timestamps
      final c2 = buildContainer();
      addTearDown(c2.dispose);
      await c2.read(websiteUpdateProvider.notifier).hydrate();
      expect(c2.read(websiteUpdateProvider).autoCheckEnabled, isFalse);
      expect(c2.read(websiteUpdateProvider).lastSuccessfulCheckAtUtc, nowUtc);
    });

    test('incompatible release, user-initiated verified download, denied install permission, signature mismatch, and cancelled install', () async {
      final nowUtc = DateTime.utc(2026, 12, 20, 12, 0);
      var manifest = validManifest(versionCode: 12, minAndroidSdk: 36);

      final client = MockClient((req) async {
        if (req.url.path.endsWith('release.json')) {
          return http.Response(jsonEncode(manifest), 200);
        }
        return http.Response.bytes(fakeApkBytes, 200);
      });
      final installer = _FakeInstaller(installedCert: trustedCert);
      final tempDir = await Directory.systemTemp.createTemp('dd_upd_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final container = ProviderContainer(
        overrides: [
          websiteUpdateProvider.overrideWith(
            () => WebsiteUpdateCoordinator(
              updateService: AppUpdateService(
                client: client,
                channel: 'website',
                expectedSigningSha256: trustedCert,
              ),
              scheduler: _FakeScheduler(),
              installer: installer,
              clock: () => nowUtc,
              isNetworkAvailable: () async => true,
              channel: 'website',
              isDebugBuild: false,
              currentVersionCode: 11,
              deviceAndroidSdk: 34,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final coord = container.read(websiteUpdateProvider.notifier);
      await coord.hydrate();

      // Incompatible minAndroidSdk (36 > 34) rejected cleanly
      await coord.checkManually();
      expect(container.read(websiteUpdateProvider).availableRelease, isNull);
      expect(container.read(websiteUpdateProvider).errorMessage, contains('Android API 36'));

      // Compatible release -> explicit user download verifies SHA-256 -> Ready to install
      manifest = validManifest(versionCode: 12, minAndroidSdk: 26);
      await coord.checkManually();
      expect(container.read(websiteUpdateProvider).availableRelease?.versionCode, 12);

      final apkFile = await coord.downloadAvailableRelease(targetDir: tempDir);
      expect(apkFile, isNotNull);
      expect(await apkFile!.exists(), isTrue);
      expect(container.read(websiteUpdateProvider).statusMessage, contains('Ready to install'));

      // Denied install permission
      installer.nextOutcome = ApkInstallOutcome.permissionDenied;
      expect(await coord.launchVerifiedInstall(), ApkInstallOutcome.permissionDenied);
      expect(container.read(websiteUpdateProvider).errorMessage, contains('permission denied'));

      // Cancelled installation
      installer.nextOutcome = ApkInstallOutcome.cancelled;
      expect(await coord.launchVerifiedInstall(), ApkInstallOutcome.cancelled);
      expect(container.read(websiteUpdateProvider).statusMessage, contains('cancelled'));

      // Signature mismatch clears verified path and blocks install
      installer.nextOutcome = ApkInstallOutcome.signatureMismatch;
      expect(await coord.launchVerifiedInstall(), ApkInstallOutcome.signatureMismatch);
      expect(container.read(websiteUpdateProvider).verifiedApkPath, isNull);
    });

    test('Play Store and Debug builds make ZERO website updater network requests and schedule ZERO tasks', () async {
      var hits = 0;
      final client = MockClient((req) async {
        hits++;
        return http.Response(jsonEncode(validManifest()), 200);
      });

      for (final scenario in [
        (channel: 'play', isDebug: false),
        (channel: 'website', isDebug: true),
      ]) {
        final scheduler = _FakeScheduler();
        final container = ProviderContainer(
          overrides: [
            websiteUpdateProvider.overrideWith(
              () => WebsiteUpdateCoordinator(
                updateService: AppUpdateService(
                  client: client,
                  channel: scenario.channel,
                ),
                scheduler: scheduler,
                installer: _FakeInstaller(),
                isNetworkAvailable: () async => true,
                channel: scenario.channel,
                isDebugBuild: scenario.isDebug,
                currentVersionCode: 11,
              ),
            ),
          ],
        );
        final coord = container.read(websiteUpdateProvider.notifier);
        await coord.hydrate();
        await coord.runAutomaticCheckIfDue();
        if (scenario.channel == 'play') {
          await coord.checkManually();
        }
        expect(container.read(websiteUpdateProvider).autoCheckEnabled, isFalse);
        expect(scheduler.scheduleCount, 0);
        expect(hits, 0, reason: 'Zero requests allowed for ${scenario.channel} debug=${scenario.isDebug}');
        container.dispose();
      }
    });
  });
}
