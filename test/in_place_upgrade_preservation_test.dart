import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/data/local/database/app_database.dart';
import 'package:dear_diary/domain/entities/wax_seal_snapshot.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/e2ee_providers.dart';
import 'package:dear_diary/services/google/google_drive_backup_service.dart';
import 'package:dear_diary/services/gratitude/gratitude_service.dart';
import 'package:dear_diary/services/security/bip39_service.dart';
import 'package:dear_diary/services/security/stamp_service.dart';
import 'package:dear_diary/services/update/app_update_service.dart';
import 'package:dear_diary/services/update/website_update_coordinator.dart';

import 'helpers/app_overrides.dart';

const _testCert =
    '2630e9f89c2397a77bc1b74270776be016559c183b675a905d83dc6bc6393635';

class _UpgradedInstaller implements WebsiteApkInstaller {
  _UpgradedInstaller({required this.installedCode, required this.versionName});

  final int installedCode;
  final String versionName;

  @override
  Future<InstalledAndroidAppInfo?> getInstalledAppInfo() async =>
      InstalledAndroidAppInfo(
        packageId: kExpectedAndroidPackageId,
        versionName: versionName,
        versionCode: installedCode,
        signingCertSha256: _testCert,
        installedAbi: 'arm64-v8a',
        supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
        sdkInt: 35,
      );

  @override
  Future<String?> getInstalledSigningCertSha256() async => _testCert;

  @override
  Future<Directory?> getUpdateCacheDirectory() async => null;

  @override
  String? get lastInstallError => null;

  @override
  Future<ApkInstallOutcome> requestExplicitInstall({
    required File verifiedApk,
    required AppReleaseMetadata metadata,
  }) async =>
      ApkInstallOutcome.launchedConfirmation;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v7.0.1 — Disposable In-Place Upgrade, Journal/Media Preservation & Backup/Restore', () {
    test('in-place upgrade (v7.0.0 -> v7.0.1) preserves SQLite entries, Urdu text, media bytes, wax seals, and clears stale update banner', () async {
      final workDir = await Directory.systemTemp.createTemp('dd_upgrade_e2e_');
      addTearDown(() async {
        if (await workDir.exists()) {
          await workDir.delete(recursive: true);
        }
      });

      final dbFile = File('${workDir.path}/dear_diary_disposable.sqlite');
      final mediaDir = Directory('${workDir.path}/media/disposable-owner');
      await mediaDir.create(recursive: true);

      // Synthetic disposable photo & audio attachment payloads
      final photoBytes = Uint8List.fromList(
        [0xFF, 0xD8, 0xFF, 0xE0, ...List<int>.generate(4096, (i) => (i * 17) & 0xFF)],
      );
      final audioBytes = Uint8List.fromList(
        [0x49, 0x44, 0x33, 0x03, ...List<int>.generate(2048, (i) => (i * 29) & 0xFF)],
      );
      final photoSha = sha256.convert(photoBytes).toString();
      final audioSha = sha256.convert(audioBytes).toString();

      final photoFile = File('${mediaDir.path}/photo_disposable_1.jpg');
      final audioFile = File('${mediaDir.path}/voice_disposable_1.m4a');
      await photoFile.writeAsBytes(photoBytes, flush: true);
      await audioFile.writeAsBytes(audioBytes, flush: true);

      // ── Phase 1: v7.0.0 (code 2016) writes journal, media, seal, and pending update notice ──
      final pendingV701 = AppReleaseMetadata(
        packageId: kExpectedAndroidPackageId,
        versionName: '7.0.1',
        versionCode: 2017,
        apkUrl:
            'https://github.com/B-max12/dear_diary/releases/download/v7.0.1/dear-diary-v7.0.1-android-arm64-v8a.apk',
        sha256Hex:
            '2222222222222222222222222222222222222222222222222222222222222222',
        sizeBytes: 120000000,
        changelog: 'v7.0.1',
        signingCertSha256: _testCert,
        selectedAbi: 'arm64-v8a',
      );

      SharedPreferences.setMockInitialValues({
        'dear_diary.local_profile': jsonEncode({
          'id': 'disposable-owner',
          'display_name': 'Test Writer',
          'bio': 'Disposable QA profile',
        }),
        'dear_diary.updater.pending_release.v1':
            jsonEncode(pendingV701.toJson()),
      });
      StampService.instance.resetCache();

      final v700Db = AppDatabase.forTesting(NativeDatabase(dbFile));
      await v700Db.customStatement(
        "INSERT INTO moods (id,user_id,name,icon) VALUES ('m-calm','disposable-owner','Calm','🌿')",
      );
      await v700Db.customStatement(
        "INSERT INTO categories (id,user_id,name,color) VALUES ('c-qa','disposable-owner','QA Journal','#2E6857')",
      );
      await v700Db.customStatement(
        "INSERT INTO diary_entries (id,user_id,entry_date,title,content,mood_id,category_id) VALUES "
        "('ent-en','disposable-owner','2026-12-26','Before Upgrade','Synthetic disposable English entry.','m-calm','c-qa'),"
        "('ent-ur','disposable-owner','2026-12-26','اپ گریڈ سے پہلے','آج موسم خوشگوار ہے اور سب محفوظ ہے۔','m-calm','c-qa')",
      );
      await v700Db.customStatement(
        "INSERT INTO media (id,user_id,entry_id,type,storage_path,thumbnail_path) VALUES "
        "('med-photo','disposable-owner','ent-en','photo','disposable-owner/photo_disposable_1.jpg','disposable-owner/photo_disposable_1.jpg'),"
        "('med-audio','disposable-owner','ent-ur','audio','disposable-owner/voice_disposable_1.m4a',NULL)",
      );

      await StampService.instance.stampEntry(
        'ent-en',
        stampedAt: DateTime.utc(2026, 12, 26, 10, 0),
        design: const WaxSealSnapshot(
          waxColorName: 'Crimson',
          shape: 'circle',
          motif: 'quillInk',
          border: 'ropeTwist',
          initialsText: 'TW',
        ),
      );
      await v700Db.close();

      // ── Phase 2: Simulated In-Place Upgrade to v7.0.1 (code 2017) ──
      // Same SQLite file, same media folder, same SharedPreferences — ZERO wipe!
      StampService.instance.resetCache();
      final v701Db = AppDatabase.forTesting(NativeDatabase(dbFile));
      addTearDown(() async => v701Db.close());

      final entries = await v701Db
          .customSelect(
            'SELECT id, title, content, mood_id, category_id FROM diary_entries ORDER BY id',
          )
          .get();
      expect(entries.length, 2);
      expect(entries[0].read<String>('id'), 'ent-en');
      expect(entries[0].read<String>('content'), 'Synthetic disposable English entry.');
      expect(entries[1].read<String>('id'), 'ent-ur');
      expect(entries[1].read<String>('title'), 'اپ گریڈ سے پہلے');
      expect(entries[1].read<String>('content'), 'آج موسم خوشگوار ہے اور سب محفوظ ہے۔');

      final mediaRows = await v701Db
          .customSelect('SELECT id, type, storage_path FROM media ORDER BY id')
          .get();
      expect(mediaRows.length, 2);
      expect(
        sha256.convert(await photoFile.readAsBytes()).toString(),
        photoSha,
      );
      expect(
        sha256.convert(await audioFile.readAsBytes()).toString(),
        audioSha,
      );

      final persistedStamp = await StampService.instance.getEntryStamp('ent-en');
      expect(persistedStamp, isNotNull);
      expect(persistedStamp!.design.motif, 'quillInk');
      expect(persistedStamp.design.initialsText, 'TW');

      // Coordinator running on v7.0.1 (code 2017) clears stale pending v7.0.1 notice
      final container = ProviderContainer(
        overrides: [
          websiteUpdateProvider.overrideWith(
            () => WebsiteUpdateCoordinator(
              installer: _UpgradedInstaller(
                installedCode: 2017,
                versionName: '7.0.1',
              ),
              channel: 'website',
              isDebugBuild: false,
              currentVersionCode: 17,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(websiteUpdateProvider.notifier).hydrate();
      expect(container.read(websiteUpdateProvider).availableRelease, isNull);
    });

    test('disposable Drive snapshot & AES-256-GCM E2EE vault backup/restore preserve entries, Urdu text, media metadata & wax seals', () async {
      final sourceDir = await Directory.systemTemp.createTemp('dd_bkp_src_');
      final restoreDir = await Directory.systemTemp.createTemp('dd_bkp_dst_');
      GratitudeService.setInstanceForTest(
        GratitudeService(directoryResolver: () async => sourceDir),
      );
      addTearDown(() async {
        GratitudeService.setInstanceForTest(null);
        if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
        if (await restoreDir.exists()) await restoreDir.delete(recursive: true);
      });

      // 1. Drive Snapshot build & restore round-trip (DB tables + media rows + wax seals)
      SharedPreferences.setMockInitialValues({
        'dear_diary.local_profile': jsonEncode({
          'id': 'qa-owner',
          'display_name': 'Disposable QA',
          'bio': 'Automated verification',
        }),
      });
      StampService.instance.resetCache();
      await StampService.instance.stampEntry(
        'bkp-entry-1',
        stampedAt: DateTime.utc(2026, 12, 26, 12, 30),
        design: const WaxSealSnapshot(
          waxColorName: 'Emerald Jade',
          shape: 'shield',
          motif: 'compass',
          border: 'laurelWreath',
        ),
      );

      final srcDb = AppDatabase.forTesting(NativeDatabase.memory());
      final dstDb = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await srcDb.close();
        await dstDb.close();
      });

      await srcDb.customStatement(
        "INSERT INTO moods (id,user_id,name,icon) VALUES ('mood-qa','qa-owner','Peaceful','✨')",
      );
      await srcDb.customStatement(
        "INSERT INTO categories (id,user_id,name,color) VALUES ('cat-qa','qa-owner','Test Cat','#6B4C35')",
      );
      await srcDb.customStatement(
        "INSERT INTO diary_entries (id,user_id,entry_date,title,content,mood_id,category_id) VALUES "
        "('bkp-entry-1','qa-owner','2026-12-26','Backup Roundtrip','یادیں محفوظ رہیں — English & Urdu text preserved.','mood-qa','cat-qa')",
      );
      await srcDb.customStatement(
        "INSERT INTO media (id,user_id,entry_id,type,storage_path,thumbnail_path) VALUES "
        "('bkp-med-1','qa-owner','bkp-entry-1','photo','qa-owner/pic1.jpg','qa-owner/pic1_t.jpg')",
      );

      final snapshot = await GoogleDriveBackupService.buildSnapshot(
        srcDb,
        sourceDir,
        'qa-owner',
      );

      SharedPreferences.setMockInitialValues({});
      StampService.instance.resetCache();

      await GoogleDriveBackupService.restoreRecords(
        dstDb,
        restoreDir,
        'fresh-owner',
        snapshot,
      );

      final restoredEntries = await dstDb
          .customSelect('SELECT id, title, content, user_id FROM diary_entries')
          .get();
      expect(restoredEntries.length, 1);
      expect(restoredEntries.first.read<String>('title'), 'Backup Roundtrip');
      expect(
        restoredEntries.first.read<String>('content'),
        'یادیں محفوظ رہیں — English & Urdu text preserved.',
      );
      expect(restoredEntries.first.read<String>('user_id'), 'fresh-owner');

      final restoredMedia = await dstDb
          .customSelect('SELECT id, type, storage_path FROM media')
          .get();
      expect(restoredMedia.length, 1);
      expect(restoredMedia.first.read<String>('type'), 'photo');

      final restoredStamp =
          await StampService.instance.getEntryStamp('bkp-entry-1');
      expect(restoredStamp, isNotNull);
      expect(restoredStamp!.design.waxColorName, 'Emerald Jade');
      expect(restoredStamp.design.motif, 'compass');

      // 2. AES-256-GCM E2EE Encrypted Local Vault export -> restore onto clean container
      final o1 = AppTestOverrides();
      addTearDown(o1.dispose);
      final c1 = ProviderContainer(overrides: o1.overrides);
      addTearDown(c1.dispose);

      await c1.read(diaryRepositoryProvider).create(
            entryDate: DateTime(2026, 12, 26),
            title: 'E2EE Disposable Entry',
            content: 'محفوظ انکرپٹڈ بیک اپ ٹیسٹ',
          );

      final phrase = Bip39Service.generateMnemonic();
      final encryptedArchive =
          await c1.read(e2eeBackupManagerProvider).createEncryptedBackup(phrase);

      final o2 = AppTestOverrides();
      addTearDown(o2.dispose);
      final c2 = ProviderContainer(overrides: o2.overrides);
      addTearDown(c2.dispose);

      final preview = await c2
          .read(e2eeBackupManagerProvider)
          .inspectBackupPreview(encryptedArchive, phrase);
      expect(preview.verifiedIntegrity, isTrue);
      expect(preview.entryCount, 1);

      final restoreOutcome = await c2
          .read(e2eeBackupManagerProvider)
          .restoreBackupToDiaryWithRollback(
            encryptedArchive,
            phrase,
            rollbackDirectoryPath: restoreDir.path,
          );
      expect(restoreOutcome.importResult.entriesImported, 1);
      expect(restoreOutcome.rollbackBackupPath, isNotNull);
      expect(File(restoreOutcome.rollbackBackupPath!).existsSync(), isTrue);
      final restoredE2ee = await c2.read(diaryRepositoryProvider).getAll();
      expect(restoredE2ee.length, 1);
      expect(restoredE2ee.first.title, 'E2EE Disposable Entry');
      expect(restoredE2ee.first.content, 'محفوظ انکرپٹڈ بیک اپ ٹیسٹ');
    });
  });
}
