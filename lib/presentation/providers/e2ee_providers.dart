import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../core/utils/date_iso.dart';
import '../../domain/entities/diary_entry_patch.dart';
import '../../services/export/import_service.dart';
import '../../services/google/google_drive_backup_service.dart';
import '../../services/gratitude/gratitude_service.dart';
import '../../services/location/footstep_service.dart';
import '../../services/reminders/reminder_service.dart';
import '../../services/security/bip39_service.dart';
import '../../services/security/e2ee_backup_service.dart';
import '../../services/study_buddy/bunbun_rig.dart';
import '../../services/study_buddy/study_buddy_controller.dart';
import 'app_providers.dart';
import 'customization_providers.dart';
import 'diary_providers.dart';
import 'diary_screen_providers.dart';
import 'favorite_entries_provider.dart';
import 'gratitude_providers.dart';
import 'lookup_providers.dart';
import 'media_providers.dart';
import 'session_provider.dart';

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

  Future<Directory> _resolveDocsDir() async {
    try {
      return await getApplicationDocumentsDirectory();
    } catch (_) {
      return Directory.systemTemp;
    }
  }

  Future<Directory> _resolveMediaDir(Directory docs) async {
    try {
      return await _ref.read(mediaDirectoryProvider.future);
    } catch (_) {
      return Directory('${docs.path}/media');
    }
  }

  Future<String> createEncryptedBackup(String mnemonic) async {
    final entries = await _ref.read(diaryRepositoryProvider).getAll();
    final owner = _ref.read(sessionReaderProvider).currentUserId!;
    final jarNotes = await GratitudeService.instance.loadNotes(owner);
    final footsteps = await FootstepService.instance.getAllFootsteps();
    final docs = await _resolveDocsDir();
    final mediaDir = await _resolveMediaDir(docs);
    final db = _ref.read(appDatabaseProvider);

    // Build complete lossless snapshot of EVERY SQL table, keepsake, stamp,
    // footstep, favorite, profile, My World theme, BunBun & customization.
    final fullSnapshot = await GoogleDriveBackupService.buildSnapshot(
      db,
      docs,
      owner,
    );

    // Embed actual photo/audio/video/document binary files (with SHA-256)
    // so a wiped or new device restores EVERY attachment identically.
    final embeddedMedia = <String, Map<String, String>>{};
    final mediaRows =
        (fullSnapshot['tables'] as Map<String, dynamic>?)?['media'] as List? ??
            const [];
    var mediaCount = 0;
    for (final raw in mediaRows) {
      if (raw is! Map || raw['deleted_at'] != null) continue;
      mediaCount++;
      for (final key in const ['storage_path', 'thumbnail_path']) {
        final rawPath = raw[key] as String?;
        if (rawPath == null || rawPath.isEmpty) continue;
        final name = rawPath.split('/').last;
        if (embeddedMedia.containsKey(name)) continue;
        if (!RegExp(r'^[A-Za-z0-9_-]+\.[A-Za-z0-9]+$').hasMatch(name)) {
          continue;
        }
        final candidates = [
          File('${mediaDir.path}/$name'),
          File('${docs.path}/media/$name'),
          File(rawPath),
        ];
        File? found;
        for (final c in candidates) {
          if (await c.exists()) {
            found = c;
            break;
          }
        }
        if (found != null) {
          final bytes = await found.readAsBytes();
          final digest = sha256.convert(bytes).toString();
          embeddedMedia[name] = {
            'sha256': digest,
            'base64': base64Encode(bytes),
          };
        }
      }
    }

    // Embed local profile avatar image if present on disk.
    Map<String, String>? embeddedAvatar;
    final profileMap = fullSnapshot['localProfile'];
    if (profileMap is Map) {
      final rawAvatar = profileMap['avatar_url'] as String?;
      if (rawAvatar != null &&
          rawAvatar.trim().isNotEmpty &&
          !rawAvatar.startsWith('http://') &&
          !rawAvatar.startsWith('https://')) {
        final avatarFile = File(rawAvatar);
        if (await avatarFile.exists()) {
          final bytes = await avatarFile.readAsBytes();
          final ext = rawAvatar.split('.').last.toLowerCase();
          embeddedAvatar = {
            'ext': RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext) ? ext : 'jpg',
            'sha256': sha256.convert(bytes).toString(),
            'base64': base64Encode(bytes),
          };
        }
      }
    }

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
      'fullSnapshot': fullSnapshot,
      if (embeddedMedia.isNotEmpty) 'embeddedMedia': embeddedMedia,
      if (embeddedAvatar != null) 'embeddedAvatar': embeddedAvatar,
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
      final map = jsonDecode(decrypted) as Map<String, dynamic>;
      final existingById = {for (final e in priorEntries) e.id: e};

      if (map['fullSnapshot'] is Map<String, dynamic>) {
        final docs = await _resolveDocsDir();
        final mediaDir = await _resolveMediaDir(docs);
        await mediaDir.create(recursive: true);

        // Restore embedded media binary files with SHA-256 verification.
        final embeddedMedia =
            map['embeddedMedia'] as Map<String, dynamic>? ?? const {};
        for (final entry in embeddedMedia.entries) {
          final name = entry.key;
          if (!RegExp(r'^[A-Za-z0-9_-]+\.[A-Za-z0-9]+$').hasMatch(name)) {
            continue;
          }
          if (entry.value is! Map) continue;
          final meta = entry.value as Map;
          final b64 = meta['base64'] as String?;
          final expectedHash = meta['sha256'] as String?;
          if (b64 == null) continue;
          final bytes = base64Decode(b64);
          if (expectedHash != null &&
              sha256.convert(bytes).toString() != expectedHash) {
            throw FormatException('Corrupted media attachment: $name');
          }
          await File('${mediaDir.path}/$name').writeAsBytes(bytes, flush: true);
        }

        // Restore embedded profile avatar image if present.
        final fullSnap = Map<String, dynamic>.from(
          map['fullSnapshot'] as Map<String, dynamic>,
        );
        if (map['embeddedAvatar'] is Map) {
          final av = map['embeddedAvatar'] as Map;
          final b64 = av['base64'] as String?;
          final ext = (av['ext'] as String?) ?? 'jpg';
          final expectedHash = av['sha256'] as String?;
          if (b64 != null && RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext)) {
            final bytes = base64Decode(b64);
            if (expectedHash == null ||
                sha256.convert(bytes).toString() == expectedHash) {
              final avatarsDir = Directory('${docs.path}/avatars');
              await avatarsDir.create(recursive: true);
              final dest = File('${avatarsDir.path}/avatar_$owner.$ext');
              await dest.writeAsBytes(bytes, flush: true);
              fullSnap['restoredAvatarPath'] = dest.path;
            }
          }
        }

        // Respect preserve-originals vs replace-conflicts for diary entries.
        final rawTables = Map<String, dynamic>.from(
          fullSnap['tables'] as Map<String, dynamic>? ?? const {},
        );
        final incomingEntries =
            (rawTables['diary_entries'] as List<dynamic>? ?? const [])
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
        var importedEntriesCount = 0;
        var skippedEntriesCount = 0;
        final preservedEntryIds = <String>{};
        final filteredEntries = <Map<String, dynamic>>[];

        for (final row in incomingEntries) {
          final id = row['id'] as String?;
          final exists = id != null && existingById.containsKey(id);
          if (exists && !replaceConflicts) {
            preservedEntryIds.add(id);
            skippedEntriesCount++;
          } else {
            if (exists) {
              replaced++;
            } else {
              importedEntriesCount++;
            }
            filteredEntries.add(row);
          }
        }
        rawTables['diary_entries'] = filteredEntries;
        if (preservedEntryIds.isNotEmpty) {
          rawTables['entry_blocks'] =
              (rawTables['entry_blocks'] as List<dynamic>? ?? const [])
                  .whereType<Map>()
                  .where((b) => !preservedEntryIds.contains(b['entry_id']))
                  .toList();
        }
        fullSnap['tables'] = rawTables;

        await GoogleDriveBackupService.restoreRecords(
          _ref.read(appDatabaseProvider),
          docs,
          owner,
          fullSnap,
        );

        _invalidateAfterFullRestore();
        await ReminderService.instance.rescheduleAllActiveReminders();
        return VaultRestoreOutcome(
          importResult: ImportResult(
            entriesImported: importedEntriesCount,
            skippedDuplicates: skippedEntriesCount,
            notesImported:
                ((fullSnap['keepsakes'] as Map?)?['gratitude_notes.json']
                            as List?)
                        ?.length ??
                    0,
            placesImported: (fullSnap['footsteps'] as List?)?.length ?? 0,
            sourceFormat: 'Dear Diary Encrypted Full Vault',
          ),
          replacedCount: replaced,
          rollbackBackupPath: rollbackPath,
        );
      }

      if (replaceConflicts) {
        final incoming = (map['entries'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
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
      _invalidateAfterFullRestore();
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

  void _invalidateAfterFullRestore() {
    _ref.invalidate(allEntriesProvider);
    _ref.invalidate(todayEntriesProvider);
    _ref.invalidate(lookupRepositoryProvider);
    _ref.invalidate(gratitudeJarsProvider);
    _ref.invalidate(gratitudeNotesProvider);
    _ref.invalidate(favoriteEntriesProvider);
    _ref.invalidate(appCustomizationsProvider);
    _ref.invalidate(myWorldConfigProvider);
    _ref.invalidate(sanctuaryAtmosphereProvider);
    _ref.invalidate(bunBunRoomPreferenceProvider);
    _ref.invalidate(bunBunSoundEnabledProvider);
    _ref.invalidate(studyBuddyProvider);
    _ref.invalidate(sessionProvider);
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
