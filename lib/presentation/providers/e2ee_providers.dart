import 'dart:isolate';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/date_iso.dart';
import '../../services/export/import_service.dart';
import '../../services/gratitude/gratitude_service.dart';
import '../../services/location/footstep_service.dart';
import '../../services/security/bip39_service.dart';
import '../../services/security/e2ee_backup_service.dart';
import 'diary_providers.dart';
import 'diary_screen_providers.dart';
import 'gratitude_providers.dart';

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
    final entries = await _ref.read(allEntriesProvider.future);
    final owner = _ref.read(sessionReaderProvider).currentUserId!;
    final jarNotes = await GratitudeService.instance.loadNotes(owner);
    final footsteps = await FootstepService.instance.getAllFootsteps();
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
    await file.writeAsString(rawVault);
    return file.path;
  }

  Future<int> verifyAndInspectBackup(String rawVault, String mnemonic) async {
    final package = EncryptedVaultPackage.deserialize(rawVault);
    final decrypted = await Isolate.run(() => E2EEBackupService.decryptVault(
      package: package,
      mnemonic: mnemonic,
    ));

    final map = jsonDecode(decrypted) as Map<String, dynamic>;
    final list = map['entries'] as List<dynamic>? ?? [];
    return list.length;
  }

  Future<ImportResult> restoreBackupToDiary(
    String rawVault,
    String mnemonic,
  ) async {
    final package = EncryptedVaultPackage.deserialize(rawVault);
    final decrypted = await Isolate.run(() => E2EEBackupService.decryptVault(
      package: package,
      mnemonic: mnemonic,
    ));

    final importer = ImportService(
      diaryRepository: _ref.read(diaryRepositoryProvider),
      ownerId: _ref.read(sessionReaderProvider).currentUserId!,
    );
    final result = await importer.importJsonString(decrypted);
    _ref.invalidate(allEntriesProvider);
    _ref.invalidate(todayEntriesProvider);
    _ref.invalidate(gratitudeNotesProvider);
    return result;
  }
}

final e2eeBackupManagerProvider = Provider<E2EEBackupManager>((ref) {
  return E2EEBackupManager(ref);
});
