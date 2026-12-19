import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/date_iso.dart';
import '../../domain/entities/diary_entry_patch.dart';
import '../../services/export/import_service.dart';
import '../../services/gratitude/gratitude_service.dart';
import '../../services/location/footstep_service.dart';
import '../../services/security/bip39_service.dart';
import '../../services/security/e2ee_backup_service.dart';
import 'diary_providers.dart';
import 'diary_screen_providers.dart';
import 'gratitude_providers.dart';
import 'media_providers.dart';

/// Pre-restore encrypted local backup inspection preview (Section 08).
class LocalVaultPreview {
  const LocalVaultPreview({
    required this.version,
    required this.createdAt,
    required this.entryCount,
    required this.mediaCount,
    required this.gratitudeCount,
    required this.footstepCount,
    required this.conflictCount,
    required this.newEntryCount,
    required this.verifiedIntegrity,
  });

  final int version;
  final DateTime createdAt;
  final int entryCount;
  final int mediaCount;
  final int gratitudeCount;
  final int footstepCount;
  final int conflictCount;
  final int newEntryCount;
  final bool verifiedIntegrity;
}

class VaultRestoreOutcome {
  const VaultRestoreOutcome({
    required this.importResult,
    required this.replacedCount,
    this.rollbackBackupPath,
  });

  final ImportResult importResult;
  final int replacedCount;
  final String? rollbackBackupPath;
}

class E2EEMnemonicNotifier extends Notifier<String> {
  @override
  String build() => Bip39Service.generateMnemonic();

  void generateNew() => state = Bip39Service.generateMnemonic();
  void setPhrase(String phrase) => state = phrase;
}

final e2eeMnemonicProvider =
    NotifierProvider<E2EEMnemonicNotifier, String>(E2EEMnemonicNotifier.new);

class E2EEBackupManager {
  const E2EEBackupManager(this._ref);

  final Ref _ref;

  Future<String> createEncryptedBackup(String mnemonic) async {
    final entries = await _ref.read(diaryRepositoryProvider).getAll();
    final owner = _ref.read(sessionReaderProvider).currentUserId!;
    final jarNotes = await GratitudeService.instance.loadNotes(owner);
    final footsteps = await FootstepService.instance.getAllFootsteps();
    var mediaCount = 0;
    try {
      final mediaRepo = _ref.read(mediaRepositoryProvider);
      for (final e in entries) {
        final items = await mediaRepo.getByEntry(e.id);
        mediaCount += items.length;
      }
    } catch (_) {}

    final payload = jsonEncode({
      'entries': entries
          .map((e) => {
                'id': e.id,
                'userId': e.userId,
                'title': e.title,
                'content': e.content,
                'entryDate': e.entryDate.toIso8601String(),
                'createdAt': e.createdAt.toIso8601String(),
                'updatedAt': e.updatedAt.toIso8601String(),
                'moodId': e.moodId,
                'categoryId': e.categoryId,
                'wordCount': e.wordCount,
              })
          .toList(),
      'mediaCount': mediaCount,
      'gratitudeNotes': jarNotes.map((n) => n.toJson()).toList(),
      'footsteps': footsteps.map((f) => f.toJson()).toList(),
    });

    final count = entries.length;
    final package = await Isolate.run(() => E2EEBackupService.encryptVault(
          rawJsonPayload: payload,
          mnemonic: mnemonic,
          entryCount: count,
        ));

    return package.serialize();
  }

  Future<String> saveVaultToFile(String rawVault) async {
    Directory? dir;
    try {
      dir = await getDownloadsDirectory();
    } catch (_) {}
    dir ??= await getApplicationDocumentsDirectory();
    final dateTag = DateIso.format(DateTime.now());
    final file = File('${dir.path}/dear_diary_vault_$dateTag.e2ee.json');
    await file.writeAsString(rawVault, flush: true);
    return file.path;
  }

  /// Verifies archive compatibility + cryptographic integrity and returns full
  /// date/count/media/conflict preview BEFORE modifying any local records.
  Future<LocalVaultPreview> inspectBackupPreview(
    String rawVault,
    String mnemonic,
  ) async {
    final package = EncryptedVaultPackage.deserialize(rawVault);
    final decrypted = await Isolate.run(() => E2EEBackupService.decryptVault(
          package: package,
          mnemonic: mnemonic,
        ));

    final map = jsonDecode(decrypted) as Map<String, dynamic>;
    final incoming = (map['entries'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final jarNotes = (map['gratitudeNotes'] as List<dynamic>? ?? const []);
    final footsteps = (map['footsteps'] as List<dynamic>? ?? const []);
    final mediaCount = (map['mediaCount'] as num?)?.toInt() ?? 0;

    final existing = await _ref.read(diaryRepositoryProvider).getAll();
    final existingIds = {for (final e in existing) e.id};
    final existingDateTitles = {
      for (final e in existing)
        '${DateIso.format(e.entryDate)}::${(e.title ?? '').trim().toLowerCase()}',
    };

    var conflicts = 0;
    for (final raw in incoming) {
      final id = raw['id'] as String?;
      final dateStr =
          (raw['entryDate'] ?? raw['date'] ?? raw['createdAt'])?.toString();
      final parsedDate = dateStr != null
          ? (ImportService.parseExportDate(dateStr) ?? DateTime.now())
          : DateTime.now();
      final key =
          '${DateIso.format(parsedDate)}::${((raw['title'] as String?) ?? '').trim().toLowerCase()}';
      if ((id != null && existingIds.contains(id)) ||
          existingDateTitles.contains(key)) {
        conflicts++;
      }
    }

    return LocalVaultPreview(
      version: package.header.version,
      createdAt: package.header.createdAt,
      entryCount: incoming.length,
      mediaCount: mediaCount,
      gratitudeCount: jarNotes.length,
      footstepCount: footsteps.length,
      conflictCount: conflicts,
      newEntryCount: (incoming.length - conflicts).clamp(0, incoming.length),
      verifiedIntegrity: true,
    );
  }

  Future<int> verifyAndInspectBackup(String rawVault, String mnemonic) async {
    final preview = await inspectBackupPreview(rawVault, mnemonic);
    return preview.entryCount;
  }

  /// Creates a recoverable local pre-restore snapshot, imports or explicitly
  /// replaces conflicts, and rolls back automatically if an error interrupts
  /// restore midway.
  Future<VaultRestoreOutcome> restoreBackupToDiaryWithRollback(
    String rawVault,
    String mnemonic, {
    bool replaceConflicts = false,
    String? rollbackDirectoryPath,
  }) async {
    final package = EncryptedVaultPackage.deserialize(rawVault);
    final decrypted = await Isolate.run(() => E2EEBackupService.decryptVault(
          package: package,
          mnemonic: mnemonic,
        ));

    final diaryRepo = _ref.read(diaryRepositoryProvider);
    final owner = _ref.read(sessionReaderProvider).currentUserId!;

    // Capture recoverable pre-restore snapshot before mutating anything!
    final priorEntries = await diaryRepo.getAll();
    String? rollbackPath;
    try {
      final dir = rollbackDirectoryPath != null
          ? Directory(rollbackDirectoryPath)
          : await getApplicationDocumentsDirectory();
      await dir.create(recursive: true);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/dear_diary_prerestore_$stamp.json');
      final snapshotPayload = jsonEncode({
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'entries': priorEntries
            .map((e) => {
                  'id': e.id,
                  'title': e.title,
                  'content': e.content,
                  'entryDate': e.entryDate.toIso8601String(),
                  'moodId': e.moodId,
                  'categoryId': e.categoryId,
                })
            .toList(),
      });
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(snapshotPayload, flush: true);
      await tmp.rename(file.path);
      rollbackPath = file.path;
    } catch (_) {}

    var replaced = 0;
    try {
      if (replaceConflicts) {
        final map = jsonDecode(decrypted) as Map<String, dynamic>;
        final incoming = (map['entries'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        final existingById = {for (final e in priorEntries) e.id: e};
        for (final raw in incoming) {
          final id = raw['id'] as String?;
          if (id != null && existingById.containsKey(id)) {
            final dateStr = (raw['entryDate'] ?? raw['date'])?.toString();
            final date = dateStr != null
                ? (ImportService.parseExportDate(dateStr) ??
                    existingById[id]!.entryDate)
                : existingById[id]!.entryDate;
            await diaryRepo.update(
              id,
              DiaryEntryPatch(
                entryDate: FieldPatch.set(date),
                title: raw['title'] is String
                    ? FieldPatch.set(raw['title'] as String)
                    : const FieldPatch.absent(),
                content: FieldPatch.set((raw['content'] as String?) ?? ''),
                moodId: raw['moodId'] is String
                    ? FieldPatch.set(raw['moodId'] as String)
                    : const FieldPatch.absent(),
                categoryId: raw['categoryId'] is String
                    ? FieldPatch.set(raw['categoryId'] as String)
                    : const FieldPatch.absent(),
              ),
            );
            replaced++;
          }
        }
      }

      final importer = ImportService(
        diaryRepository: diaryRepo,
        ownerId: owner,
      );
      final result = await importer.importJsonString(decrypted);
      _ref.invalidate(allEntriesProvider);
      _ref.invalidate(todayEntriesProvider);
      _ref.invalidate(gratitudeNotesProvider);
      return VaultRestoreOutcome(
        importResult: result,
        replacedCount: replaced,
        rollbackBackupPath: rollbackPath,
      );
    } catch (_) {
      // Roll back modified entries to prior state cleanly on mid-restore failure.
      for (final prior in priorEntries) {
        try {
          await diaryRepo.update(
            prior.id,
            DiaryEntryPatch(
              entryDate: FieldPatch.set(prior.entryDate),
              title: prior.title != null
                  ? FieldPatch.set(prior.title!)
                  : const FieldPatch.absent(),
              content: FieldPatch.set(prior.content),
              moodId: FieldPatch.set(prior.moodId),
              categoryId: FieldPatch.set(prior.categoryId),
            ),
          );
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<ImportResult> restoreBackupToDiary(
    String rawVault,
    String mnemonic,
  ) async {
    final outcome = await restoreBackupToDiaryWithRollback(rawVault, mnemonic);
    return outcome.importResult;
  }
}

final e2eeBackupManagerProvider = Provider<E2EEBackupManager>((ref) {
  return E2EEBackupManager(ref);
});
