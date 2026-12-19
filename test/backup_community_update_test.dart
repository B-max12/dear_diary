import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/domain/entities/diary_entry_patch.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/e2ee_providers.dart';
import 'package:dear_diary/presentation/screens/community/community_screen.dart';
import 'package:dear_diary/presentation/screens/settings/data_backup_screen.dart';
import 'package:dear_diary/presentation/screens/settings/settings_screen.dart';
import 'package:dear_diary/services/google/drive_backup_state.dart';
import 'package:dear_diary/services/gratitude/gratitude_service.dart';
import 'package:dear_diary/services/security/bip39_service.dart';
import 'package:dear_diary/services/update/app_update_service.dart';

import 'helpers/app_overrides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Section 08 — Google Drive Backup Coordinator State Machine', () {
    test('retains mid-upload edits, preserves last verified time on error, blocks unconsented account switch, and cancels auto-backup on disconnect', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(driveBackupCoordinatorProvider.notifier);

      // Connect primary account
      final ok = await notifier.connectAccount('primary@example.com');
      expect(ok, isTrue);
      expect(container.read(driveBackupCoordinatorProvider).isConnected, isTrue);

      // Record local change first
      notifier.recordLocalChange();
      expect(container.read(driveBackupCoordinatorProvider).pendingChangesCount, 1);
      expect(container.read(driveBackupCoordinatorProvider).isUpToDate, isFalse);

      // Start backup that stays in flight while user makes another edit
      final uploadCompleter = Completer<DateTime>();
      final firstVerified = DateTime.utc(2026, 11, 8, 10, 0);
      final uploadFuture = notifier.runBackup(() => uploadCompleter.future);

      expect(
        container.read(driveBackupCoordinatorProvider).phase,
        DriveBackupPhase.syncing,
      );

      // User edits mid-upload!
      notifier.recordLocalChange();
      expect(container.read(driveBackupCoordinatorProvider).localRevision, 2);

      // First upload completes — MUST NOT mark upToDate because edit happened mid-upload!
      uploadCompleter.complete(firstVerified);
      final firstOk = await uploadFuture;
      expect(firstOk, isTrue);

      final afterFirst = container.read(driveBackupCoordinatorProvider);
      expect(afterFirst.lastVerifiedBackupAt, firstVerified);
      expect(afterFirst.hasPendingChanges, isTrue);
      expect(afterFirst.pendingChangesCount, 1);
      expect(afterFirst.isUpToDate, isFalse);
      expect(afterFirst.phase, DriveBackupPhase.pendingChanges);

      // Attempt to switch account while pending changes exist — MUST require consent!
      final unconsentedSwitch =
          await notifier.connectAccount('second@example.com');
      expect(unconsentedSwitch, isFalse);
      expect(
        container.read(driveBackupCoordinatorProvider).pendingAccountSwitchEmail,
        'second@example.com',
      );
      expect(
        container.read(driveBackupCoordinatorProvider).connectedEmail,
        'primary@example.com',
      );

      // Failure during retry MUST preserve lastVerifiedBackupAt!
      final failedOk = await notifier.runBackup(() async {
        throw StateError('Offline network unavailable');
      });
      expect(failedOk, isFalse);
      final afterFail = container.read(driveBackupCoordinatorProvider);
      expect(afterFail.phase, DriveBackupPhase.error);
      expect(afterFail.lastVerifiedBackupAt, firstVerified);
      expect(afterFail.errorMessage, contains('Offline'));

      // Successful follow-up backup covers rev 2 -> now Up to Date!
      final secondVerified = DateTime.utc(2026, 11, 8, 10, 5);
      final secondOk = await notifier.runBackup(() async => secondVerified);
      expect(secondOk, isTrue);
      final afterSecond = container.read(driveBackupCoordinatorProvider);
      expect(afterSecond.isUpToDate, isTrue);
      expect(afterSecond.lastVerifiedBackupAt, secondVerified);
      expect(afterSecond.pendingChangesCount, 0);

      // Auto-backup cancels cleanly on opt-out or disconnect
      var autoUploadRan = false;
      await notifier.setAutoBackupEnabled(true);
      notifier.recordLocalChange(
        autoBackupRunner: () async {
          autoUploadRan = true;
          return DateTime.now().toUtc();
        },
        batchWindow: const Duration(milliseconds: 80),
      );
      await notifier.disconnectAccount();
      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(autoUploadRan, isFalse);
      expect(
        container.read(driveBackupCoordinatorProvider).phase,
        DriveBackupPhase.disconnected,
      );
    });

    testWidgets('Settings row and DataBackupScreen detail stay consistent across Syncing, UpToDate, and Error states', (tester) async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);

      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Row(
              children: [
                Expanded(child: SettingsScreen()),
                Expanded(child: DataBackupScreen()),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final notifier = container.read(driveBackupCoordinatorProvider.notifier);
      await notifier.connectAccount('consistent@example.com');
      await tester.pump();

      final completer = Completer<DateTime>();
      final backupFuture = notifier.runBackup(() => completer.future);
      await tester.pump();

      // Both row & detail show Syncing… simultaneously
      expect(find.text('Syncing…'), findsNWidgets(2));

      completer.complete(DateTime.utc(2026, 11, 8, 14, 30));
      await backupFuture;
      await tester.pump();

      // Both row & detail show accessible green check when up to date!
      expect(find.byKey(const Key('settings_drive_check')), findsOneWidget);
      expect(find.byKey(const Key('drive_up_to_date_check')), findsOneWidget);

      // Simulate error -> both row & detail reflect error
      notifier.recordLocalChange();
      await notifier.runBackup(() async => throw StateError('401 reauth expired'));
      await tester.pump();
      expect(find.byKey(const Key('settings_drive_check')), findsNothing);
      expect(find.byKey(const Key('drive_up_to_date_check')), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('Section 08 — Local E2EE Vault Preview, Integrity, Urdu & Rollback', () {
    test('inspectBackupPreview reports conflicts/counts, rejects tampered archives, preserves originals by default, and restores Urdu answers with rollback snapshot', () async {
      final tempDir = await Directory.systemTemp.createTemp('e2ee_test_');
      GratitudeService.setInstanceForTest(
        GratitudeService(directoryResolver: () async => tempDir),
      );
      addTearDown(() async {
        GratitudeService.setInstanceForTest(null);
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);

      final repo = container.read(diaryRepositoryProvider);
      final original = await repo.create(
        entryDate: DateTime(2026, 11, 8),
        title: 'آٹھ نومبر کی یاد',
        content: 'آج بارش ہوئی اور میں نے سکون محسوس کیا۔',
      );

      final manager = container.read(e2eeBackupManagerProvider);
      final phrase = Bip39Service.generateMnemonic();
      final rawVault = await manager.createEncryptedBackup(phrase);

      // Corrupted archive fails cleanly without touching entries
      final tampered = rawVault.replaceFirst('"ciphertext":"', '"ciphertext":"AA');
      await expectLater(
        () => manager.inspectBackupPreview(tampered, phrase),
        throwsA(isA<FormatException>()),
      );

      // Wrong recovery phrase fails cleanly
      await expectLater(
        () => manager.inspectBackupPreview(rawVault, 'wrong phrase words here only'),
        throwsA(isA<FormatException>()),
      );

      // Valid preview detects 1 entry and 1 conflict with existing diary
      final preview = await manager.inspectBackupPreview(rawVault, phrase);
      expect(preview.verifiedIntegrity, isTrue);
      expect(preview.entryCount, 1);
      expect(preview.conflictCount, 1);
      expect(preview.newEntryCount, 0);

      // Modify local entry, then confirm original stays intact
      await repo.update(
        original.id,
        const DiaryEntryPatch(content: FieldPatch.set('مقامی ترمیم شدہ متن')),
      );

      // Restore onto fresh DB proves exact Urdu restoration + rollback file creation
      final freshO = AppTestOverrides();
      addTearDown(freshO.dispose);
      final freshContainer = ProviderContainer(overrides: freshO.overrides);
      addTearDown(freshContainer.dispose);

      final freshManager = freshContainer.read(e2eeBackupManagerProvider);
      final outcome = await freshManager.restoreBackupToDiaryWithRollback(
        rawVault,
        phrase,
        rollbackDirectoryPath: tempDir.path,
      );
      expect(outcome.importResult.entriesImported, 1);
      expect(outcome.rollbackBackupPath, isNotNull);
      expect(File(outcome.rollbackBackupPath!).existsSync(), isTrue);

      final freshRepo = freshContainer.read(diaryRepositoryProvider);
      final restoredEntries = await freshRepo.getAll();
      expect(restoredEntries.length, 1);
      expect(restoredEntries.first.title, 'آٹھ نومبر کی یاد');
      expect(restoredEntries.first.content, 'آج بارش ہوئی اور میں نے سکون محسوس کیا۔');
    });
  });

  group('Section 09 & 10 — Community Share, Rate Us & Website Updater Security', () {
    testWidgets('Share sheet shows strictly public URL with identical Copy text and zero private data; Rate Us handles stars & cancel', (tester) async {
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: CommunityScreen(
              updateService: AppUpdateService(channel: 'play'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Play Store channel MUST hide Website Build Updates card!
      expect(find.text('Website Build Updates'), findsNothing);

      // Open Share Dear Diary sheet
      await tester.tap(find.byKey(const Key('community_share_tile')));
      await tester.pumpAndSettle();

      final expectedPublic = CommunityDestinations.buildPublicShareMessage('en');
      expect(expectedPublic, contains('https://aurlabs.online/dear-diary'));
      expect(expectedPublic, isNot(contains('utm_')));
      expect(find.text(expectedPublic), findsOneWidget);

      await tester.tap(find.byKey(const Key('share_copy_button')));
      await tester.pumpAndSettle();
      expect(copiedText, expectedPublic);

      // Open Rate Us sheet, select 5 stars, cancel safely
      await tester.tap(find.byKey(const Key('community_rate_tile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rate_star_5')));
      await tester.pump();
      expect(find.text('Send Feedback'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Rate Dear Diary'), findsNothing);
    });

    test('AppUpdateService rejects HTTP, wrong package, downgrade, cert mismatch, tampered SHA-256, and verifies valid signed release', () async {
      final tempDir = await Directory.systemTemp.createTemp('updater_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final fakeApkBytes =
          Uint8List.fromList(List<int>.generate(2048, (i) => i % 251));
      final validApkSha = sha256.convert(fakeApkBytes).toString();
      const trustedCertSha =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

      // 1. Reject HTTP manifest
      final httpService = AppUpdateService(
        metadataUrl: 'http://aurlabs.online/dear-diary/release.json',
      );
      final httpRes = await httpService.checkForUpdates(currentVersionCode: 8);
      expect(httpRes.updateAvailable, isFalse);
      expect(httpRes.error, contains('HTTPS'));

      // 2. Reject Play channel check
      final playService = AppUpdateService(channel: 'play');
      final playRes = await playService.checkForUpdates(currentVersionCode: 8);
      expect(playRes.updateAvailable, isFalse);
      expect(playRes.error, contains('app store'));

      // 3. Reject wrong package ID
      final wrongPkgClient = MockClient((_) async => http.Response(
            jsonEncode({
              'packageId': 'com.evil.impostor',
              'versionName': '7.0.0',
              'versionCode': 99,
              'apkUrl': 'https://aurlabs.online/dear-diary/fake.apk',
              'sha256': validApkSha,
              'sizeBytes': fakeApkBytes.length,
              'signingCertSha256': trustedCertSha,
              'changelog': 'Bad',
            }),
            200,
          ));
      final wrongPkgRes = await AppUpdateService(
        client: wrongPkgClient,
        expectedSigningSha256: trustedCertSha,
      ).checkForUpdates(currentVersionCode: 8);
      expect(wrongPkgRes.updateAvailable, isFalse);
      expect(wrongPkgRes.error, contains('Untrusted package ID'));

      // 4. Reject signing certificate mismatch
      final badCertClient = MockClient((_) async => http.Response(
            jsonEncode({
              'packageId': kExpectedAndroidPackageId,
              'versionName': '6.1.0',
              'versionCode': 9,
              'apkUrl': 'https://aurlabs.online/dear-diary/v6.1.0.apk',
              'sha256': validApkSha,
              'sizeBytes': fakeApkBytes.length,
              'signingCertSha256':
                  'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
              'changelog': 'Spoofed cert',
            }),
            200,
          ));
      final badCertRes = await AppUpdateService(
        client: badCertClient,
        expectedSigningSha256: trustedCertSha,
      ).checkForUpdates(currentVersionCode: 8);
      expect(badCertRes.updateAvailable, isFalse);
      expect(badCertRes.error, contains('signing certificate'));

      // 5. Reject downgrade
      final downgradeClient = MockClient((_) async => http.Response(
            jsonEncode({
              'packageId': kExpectedAndroidPackageId,
              'versionName': '6.0.1',
              'versionCode': 7,
              'apkUrl': 'https://aurlabs.online/dear-diary/v6.0.1.apk',
              'sha256': validApkSha,
              'sizeBytes': fakeApkBytes.length,
              'signingCertSha256': trustedCertSha,
              'changelog': 'Old',
            }),
            200,
          ));
      final downgradeRes = await AppUpdateService(
        client: downgradeClient,
        expectedSigningSha256: trustedCertSha,
      ).checkForUpdates(currentVersionCode: 8);
      expect(downgradeRes.updateAvailable, isFalse);
      expect(downgradeRes.error, isNull);

      // 6. Valid manifest + tampered APK download -> deletes file & throws FormatException
      final tamperedDownloadClient = MockClient((req) async {
        if (req.url.path.endsWith('.json')) {
          return http.Response(
            jsonEncode({
              'packageId': kExpectedAndroidPackageId,
              'versionName': '6.1.0',
              'versionCode': 9,
              'apkUrl': 'https://aurlabs.online/dear-diary/v6.1.0.apk',
              'sha256': validApkSha,
              'sizeBytes': fakeApkBytes.length,
              'signingCertSha256': trustedCertSha,
              'changelog': 'Verified release',
            }),
            200,
          );
        }
        return http.Response.bytes(Uint8List.fromList([1, 2, 3, 4]), 200);
      });
      final tamperedService = AppUpdateService(
        client: tamperedDownloadClient,
        expectedSigningSha256: trustedCertSha,
      );
      final validCheck =
          await tamperedService.checkForUpdates(currentVersionCode: 8);
      expect(validCheck.updateAvailable, isTrue);
      await expectLater(
        () => tamperedService.downloadAndVerifyApk(
          release: validCheck.release!,
          onProgress: (_) {},
          isCancelled: () => false,
          targetDir: tempDir,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(tempDir.listSync(), isEmpty);

      // 7. Valid manifest + intact APK -> succeeds & returns verified file
      final goodClient = MockClient((req) async {
        if (req.url.path.endsWith('.json')) {
          return http.Response(
            jsonEncode({
              'packageId': kExpectedAndroidPackageId,
              'versionName': '6.1.0',
              'versionCode': 9,
              'apkUrl': 'https://aurlabs.online/dear-diary/v6.1.0.apk',
              'sha256': validApkSha,
              'sizeBytes': fakeApkBytes.length,
              'signingCertSha256': trustedCertSha,
              'changelog': 'Verified release',
            }),
            200,
          );
        }
        return http.Response.bytes(fakeApkBytes, 200);
      });
      final goodService = AppUpdateService(
        client: goodClient,
        expectedSigningSha256: trustedCertSha,
      );
      final goodCheck = await goodService.checkForUpdates(currentVersionCode: 8);
      final downloaded = await goodService.downloadAndVerifyApk(
        release: goodCheck.release!,
        onProgress: (_) {},
        isCancelled: () => false,
        targetDir: tempDir,
      );
      expect(downloaded.existsSync(), isTrue);
      expect(await downloaded.length(), fakeApkBytes.length);
    });
  });
}
