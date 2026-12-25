import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/letter_cipher.dart';
import '../../data/local/database/app_database.dart';
import '../location/footstep_service.dart';
import '../security/stamp_service.dart';
import 'google_auth_service.dart';

/// Metadata for a backup snapshot stored in the user's Google Drive `appDataFolder`.
class DriveBackupMetadata {
  const DriveBackupMetadata({
    required this.fileId,
    required this.fileName,
    required this.createdAt,
    required this.sizeBytes,
  });

  final String fileId;
  final String fileName;
  final DateTime createdAt;
  final int sizeBytes;
}

class DriveStorageQuota {
  const DriveStorageQuota({
    required this.usageBytes,
    required this.limitBytes,
  });

  final int usageBytes;
  final int limitBytes;
}

/// Backs up and restores Dear Diary's local SQLite data, attachments, keepsakes,
/// profile identity/avatar, footsteps, and wax seals to the user's private
/// Google Drive `appDataFolder` (`drive.appdata` scope).
class GoogleDriveBackupService {
  GoogleDriveBackupService._();
  static final GoogleDriveBackupService instance = GoogleDriveBackupService._();

  static const String _backupPrefix = 'dear_diary_backup_';
  static const _keepsakeFiles = {
    'time_capsules.json',
    'dream_entries.json',
    'gratitude_jars.json',
    'gratitude_notes.json',
    'reminders.json',
    'private_contacts.json',
    'vault_records.json',
  };
  static const String _relationshipFile = 'relationship_metadata.json';
  static const _portablePreferences = {
    'dear_diary.customizations.v1',
    'dear_diary.custom_templates.v1',
    'dear_diary.notebook_settings',
    'dear_diary_saved_sound_mixes_v1',
    'dear_diary.companion_profile_v1',
    'dear_diary_smart_reminders_v1',
    'dear_diary_default_seal_design',
    'dear_diary_seal_collection',
    'dear_diary_custom_signatures',
    'dear_diary.my_world_config.v1',
    'dear_diary.sanctuary_atmosphere.v1',
    'dear_diary.bunbun_room_pref.v1',
    'dear_diary.study_buddy_session.v1',
    'dear_diary.gratitude_jar_palette.v1',
    'app_theme_mode',
    'app_vintage_theme_type',
  };

  static const _portableBoolPreferences = {
    'dear_diary.gratitude_jar_sound_enabled.v1',
    'dear_diary.bunbun_sound_enabled.v1',
  };

  static const String _favoritesPrefKey = 'dear_diary.favorite_entries.v1';
  static const String _jar75FlourishPrefix = 'dear_diary.jar_75_flourish.';

  static const String _localProfilePrefKey = 'dear_diary.local_profile';
  static const String _footstepsPrefKey = 'dear_diary_footsteps';
  static const String _entryStampPrefix = 'dear_diary_stamp_entry_';
  static const String _letterStampPrefix = 'dear_diary_stamp_letter_';

  static const String _mediaPrefix = 'dear_diary_media_';
  static const String _lastBackupPrefKey = 'dear_diary.last_drive_backup_iso';
  static const String _autoBackupPrefKey = 'dear_diary.auto_drive_backup';

  static const List<String> _sqlTables = [
    'profiles',
    'categories',
    'moods',
    'diary_entries',
    'entry_blocks',
    'media',
    'private_letters',
    'routine_tasks',
    'routine_completions',
    'daily_reflections',
    'quran_reflections',
    'ai_conversations',
    'ai_messages',
    'ai_summaries',
    'ai_insights',
  ];

  /// Compresses a UTF-8 JSON string using GZip.
  static Uint8List compressPayload(String jsonPayload) {
    final rawBytes = utf8.encode(jsonPayload);
    return Uint8List.fromList(gzip.encode(rawBytes));
  }

  /// Decompresses backup bytes. Automatically detects GZip magic header
  /// (0x1f, 0x8b) and falls back to plain UTF-8 for legacy uncompressed backups.
  static String decompressPayload(List<int> bytes) {
    if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
      return utf8.decode(gzip.decode(bytes));
    }
    return utf8.decode(bytes);
  }

  Future<drive.DriveApi?> _getDriveApi() async {
    final client = await GoogleAuthService.instance.getAuthClient(
      scopes: GoogleAuthService.driveScopes,
    );
    if (client == null) return null;
    return drive.DriveApi(client);
  }

  Future<DateTime?> getLastBackupTime() async {
    final prefs = await SharedPreferences.getInstance();
    final iso = prefs.getString(_lastBackupPrefKey);
    return iso != null ? DateTime.tryParse(iso) : null;
  }

  Future<bool> isAutoBackupEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoBackupPrefKey) ?? false;
  }

  Future<void> setAutoBackupEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoBackupPrefKey, enabled);
  }

  /// Creates a JSON backup snapshot of local SQLite tables + attachments +
  /// keepsakes + preferences and uploads it to Google Drive `appDataFolder`.
  Future<DriveBackupMetadata> createBackup(
    AppDatabase db, {
    required String owner,
    bool includeMedia = true,
  }) async {
    final api = await _getDriveApi();
    if (api == null) {
      throw StateError('Google Drive sign-in was cancelled or unavailable.');
    }

    final docs = await getApplicationDocumentsDirectory();
    final payload = await buildSnapshot(db, docs, owner);
    final mediaFiles = <String, String>{};
    if (includeMedia) {
      for (final name in _mediaNames(payload['tables']['media'])) {
        final file = File('${docs.path}/media/$name');
        if (!await file.exists()) continue;
        final digest = (await sha256.bind(file.openRead()).first).toString();
        final remote = await api.files.create(
          drive.File()
            ..name = 'attachment_$digest'
            ..parents = ['appDataFolder'],
          uploadMedia: drive.Media(file.openRead(), await file.length()),
          $fields: 'id',
        );
        mediaFiles[name] = '${remote.id!}:$digest';
      }

      // Also upload local profile avatar image if present on disk.
      final avatarFile = _resolveLocalProfileAvatar(payload, docs, owner);
      if (avatarFile != null && await avatarFile.exists()) {
        final digest =
            (await sha256.bind(avatarFile.openRead()).first).toString();
        final ext = _safeExtension(avatarFile.path);
        final remote = await api.files.create(
          drive.File()
            ..name = 'avatar_$digest.$ext'
            ..parents = ['appDataFolder'],
          uploadMedia:
              drive.Media(avatarFile.openRead(), await avatarFile.length()),
          $fields: 'id',
        );
        payload['profileAvatarAttachment'] = '${remote.id!}:$digest:$ext';
      }
    }
    payload['attachments'] = mediaFiles;
    payload['includesMedia'] = includeMedia;
    final now = DateTime.now().toUtc();
    final bytes = compressPayload(jsonEncode(payload));
    final fileName =
        '$_backupPrefix${now.toIso8601String().replaceAll(':', '-')}.json.gz';

    final driveFile = drive.File()
      ..name = fileName
      ..parents = ['appDataFolder']
      ..mimeType = 'application/gzip';

    final media = drive.Media(Stream.value(bytes), bytes.length);
    final uploaded = await api.files.create(
      driveFile,
      uploadMedia: media,
      $fields: 'id, name, createdTime, size',
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastBackupPrefKey, now.toIso8601String());

    return DriveBackupMetadata(
      fileId: uploaded.id ?? '',
      fileName: uploaded.name ?? fileName,
      createdAt: uploaded.createdTime ?? now,
      sizeBytes: int.tryParse(uploaded.size ?? '') ?? bytes.length,
    );
  }

  static File? _resolveLocalProfileAvatar(
    Map<String, dynamic> payload,
    Directory docs,
    String owner,
  ) {
    final profile = payload['localProfile'];
    if (profile is Map) {
      final rawUrl = profile['avatar_url'] as String?;
      if (rawUrl != null &&
          rawUrl.trim().isNotEmpty &&
          !rawUrl.startsWith('http://') &&
          !rawUrl.startsWith('https://')) {
        final candidate = File(rawUrl);
        if (candidate.existsSync()) return candidate;
      }
    }
    final fallback = File('${docs.path}/avatars/avatar_$owner.jpg');
    if (fallback.existsSync()) return fallback;
    return null;
  }

  static String _safeExtension(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    if (dot < 0) return 'jpg';
    final ext = name.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext) ? ext : 'jpg';
  }

  static Iterable<String> _mediaNames(dynamic rows) sync* {
    for (final row in rows as List) {
      if (row['deleted_at'] != null) continue;
      for (final key in ['storage_path', 'thumbnail_path']) {
        final path = row[key] as String?;
        if (path == null || path.isEmpty) continue;
        final name = path.split('/').last;
        if (!RegExp(r'^[A-Za-z0-9_-]+\.[A-Za-z0-9]+$').hasMatch(name)) {
          throw const FormatException('Invalid attachment name.');
        }
        yield name;
      }
    }
  }

  static Future<Map<String, dynamic>> buildSnapshot(
    AppDatabase db,
    Directory docs,
    String owner,
  ) async {
    final tables = <String, dynamic>{};
    await db.transaction(() async {
      for (final table in _sqlTables) {
        final column = table == 'profiles' ? 'id' : 'user_id';
        final rows = await db.customSelect(
          'SELECT * FROM $table WHERE $column = ?',
          variables: [Variable.withString(owner)],
        ).get();
        tables[table] = rows.map((r) => r.data).toList();
      }
    });

    final ownedEntryIds = {
      for (final row in tables['diary_entries'] as List? ?? const [])
        if (row['id'] is String) row['id'] as String,
    };
    final ownedLetterIds = {
      for (final row in tables['private_letters'] as List? ?? const [])
        if (row['id'] is String) row['id'] as String,
    };

    final keepsakes = <String, dynamic>{};
    for (final name in _keepsakeFiles) {
      final file = File('${docs.path}/$name');
      if (!await file.exists()) continue;
      final records = jsonDecode(await file.readAsString()) as List;
      keepsakes[name] = records.where((row) => _belongsTo(row, owner)).toList();
    }

    final relFile = File('${docs.path}/$_relationshipFile');
    Map<String, dynamic>? relationships;
    if (await relFile.exists()) {
      try {
        final decoded = jsonDecode(await relFile.readAsString());
        if (decoded is Map<String, dynamic>) {
          relationships = decoded;
        }
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    final portablePrefs = <String, String>{
      for (final key in _portablePreferences)
        if (prefs.getString(key) case final val?) key: val,
    };

    // Include portable boolean preferences & Gratitude Jar 75% milestone flags.
    final portableBools = <String, bool>{
      for (final key in _portableBoolPreferences)
        if (prefs.getBool(key) case final val?) key: val,
    };
    final ownedJarIds = {
      for (final row in keepsakes['gratitude_jars.json'] as List? ?? const [])
        if (row is Map && row['id'] is String) row['id'] as String,
    };
    for (final jarId in ownedJarIds) {
      final key = '$_jar75FlourishPrefix$jarId';
      if (prefs.getBool(key) case final val?) {
        portableBools[key] = val;
      }
    }

    // Include favorited entry IDs scoped strictly to owned entries.
    final rawFavorites = prefs.getStringList(_favoritesPrefKey);
    final favoriteEntries = rawFavorites
        ?.where(ownedEntryIds.contains)
        .toSet()
        .toList();

    // Include wax-seal stamps scoped strictly to owned entries & letters.
    final stamps = <String, String>{};
    for (final id in ownedEntryIds) {
      final key = '$_entryStampPrefix$id';
      if (prefs.getString(key) case final raw?) {
        stamps[key] = raw;
      }
    }
    for (final id in ownedLetterIds) {
      final key = '$_letterStampPrefix$id';
      if (prefs.getString(key) case final raw?) {
        stamps[key] = raw;
      }
    }

    // Include entry map footsteps scoped to owned entries.
    List<dynamic>? footsteps;
    final rawFootsteps = prefs.getString(_footstepsPrefKey);
    if (rawFootsteps != null && rawFootsteps.isNotEmpty) {
      try {
        final parsed = jsonDecode(rawFootsteps) as List<dynamic>;
        footsteps = parsed
            .whereType<Map<String, dynamic>>()
            .where((f) => ownedEntryIds.contains(f['entryId']))
            .toList();
      } catch (_) {}
    }

    // Include local journal profile metadata when matching active owner.
    Map<String, dynamic>? localProfile;
    final rawProfile = prefs.getString(_localProfilePrefKey);
    if (rawProfile != null && rawProfile.isNotEmpty) {
      try {
        final parsed = jsonDecode(rawProfile) as Map<String, dynamic>;
        if (parsed['id'] == owner) {
          localProfile = parsed;
        }
      } catch (_) {}
    }

    return {
      'version': 2,
      'app': 'dear_diary',
      'owner': owner,
      'tables': tables,
      'keepsakes': keepsakes,
      if (relationships != null) 'relationships': relationships,
      'prefs': portablePrefs,
      if (portableBools.isNotEmpty) 'boolPrefs': portableBools,
      if (favoriteEntries != null && favoriteEntries.isNotEmpty)
        'favoriteEntries': favoriteEntries,
      if (stamps.isNotEmpty) 'stamps': stamps,
      if (footsteps != null) 'footsteps': footsteps,
      if (localProfile != null) 'localProfile': localProfile,
    };
  }

  static bool _belongsTo(dynamic row, String owner) {
    final id = row['userId'];
    return id == null || id == '' || id == 'local_user' || id == owner;
  }

  Future<bool> deleteBackup(String fileId) async {
    try {
      final api = await _getDriveApi();
      if (api == null) return false;
      await api.files.delete(fileId);
      return true;
    } catch (e) {
      debugPrint('[GoogleDriveBackup] deleteBackup error: $e');
      return false;
    }
  }

  Future<DriveStorageQuota?> getDriveQuota() async {
    try {
      final api = await _getDriveApi();
      if (api == null) return null;
      final about = await api.about.get($fields: 'storageQuota');
      final q = about.storageQuota;
      if (q == null) return null;
      return DriveStorageQuota(
        usageBytes: int.tryParse(q.usageInDrive ?? q.usage ?? '') ?? 0,
        limitBytes: int.tryParse(q.limit ?? '') ?? 0,
      );
    } catch (e) {
      debugPrint('[GoogleDriveBackup] getDriveQuota error: $e');
      return null;
    }
  }

  /// Lists available backups in Google Drive `appDataFolder`, newest first.
  Future<List<DriveBackupMetadata>> listBackups() async {
    final api = await _getDriveApi();
    if (api == null) return const [];

    final res = await api.files.list(
      spaces: 'appDataFolder',
      q: "name contains '$_backupPrefix' and trashed = false",
      orderBy: 'createdTime desc',
      pageSize: 20,
      $fields: 'files(id, name, createdTime, size)',
    );

    final files = res.files ?? const [];
    return files
        .where((f) => f.id != null)
        .map(
          (f) => DriveBackupMetadata(
            fileId: f.id!,
            fileName: f.name ?? 'Backup',
            createdAt: f.createdTime ?? DateTime.now(),
            sizeBytes: int.tryParse(f.size ?? '') ?? 0,
          ),
        )
        .toList();
  }

  /// Downloads and restores the latest (or specified) backup from Google Drive.
  Future<int> restoreBackup(
    AppDatabase db, {
    required String owner,
    String? fileId,
  }) async {
    final api = await _getDriveApi();
    if (api == null) {
      throw StateError('Google Drive sign-in was cancelled or unavailable.');
    }

    var targetId = fileId;
    if (targetId == null) {
      final backups = await listBackups();
      if (backups.isEmpty) {
        throw StateError('No Google Drive backups found for this account.');
      }
      targetId = backups.first.fileId;
    }

    final media = await api.files.get(
      targetId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final chunks = <int>[];
    await for (final chunk in media.stream) {
      chunks.addAll(chunk);
    }

    final decoded =
        jsonDecode(decompressPayload(chunks)) as Map<String, dynamic>;
    if (decoded['app'] != 'dear_diary' || !{1, 2}.contains(decoded['version'])) {
      throw const FormatException('Unsupported Drive snapshot.');
    }
    final tables = decoded['tables'] as Map<String, dynamic>;
    final docs = await getApplicationDocumentsDirectory();
    final mediaDir = Directory('${docs.path}/media');
    await mediaDir.create(recursive: true);
    final names = _mediaNames(tables['media'] ?? []).toSet();
    final attachments = decoded['attachments'] as Map<String, dynamic>? ?? {};
    final sourceOwners = <String>{};
    for (final table in _sqlTables.where((t) => t != 'profiles')) {
      for (final row in tables[table] as List? ?? []) {
        if (row['user_id'] is String) sourceOwners.add(row['user_id'] as String);
      }
    }
    if (sourceOwners.length > 1 ||
        (decoded['version'] == 2 &&
            sourceOwners.any((id) => id != decoded['owner']))) {
      throw const FormatException(
        'This snapshot contains records from multiple journals.',
      );
    }
    if (decoded['version'] == 1 || decoded['includesMedia'] == true) {
      for (final name in names) {
        String? id;
        String? digest;
        if (decoded['version'] == 1) {
          final matches = await api.files.list(
            spaces: 'appDataFolder',
            q: "name = '$_mediaPrefix$name' and trashed = false",
            $fields: 'files(id)',
          );
          id = matches.files?.firstOrNull?.id;
          if (id == null) {
            throw FormatException('Legacy attachment unavailable: $name');
          }
        } else {
          final descriptor = attachments[name] as String?;
          if (descriptor == null) {
            throw FormatException('Missing attachment: $name');
          }
          final parts = descriptor.split(':');
          if (parts.length != 2) {
            throw const FormatException('Invalid attachment record.');
          }
          id = parts[0];
          digest = parts[1];
        }
        final file = File('${mediaDir.path}/$name');
        if (digest != null &&
            await file.exists() &&
            (await sha256.bind(file.openRead()).first).toString() == digest) {
          continue;
        }
        final response = await api.files.get(
          id,
          downloadOptions: drive.DownloadOptions.fullMedia,
        ) as drive.Media;
        final temp = await Directory.systemTemp.createTemp('diary-restore-');
        try {
          final staged = File('${temp.path}/$name');
          await response.stream.pipe(staged.openWrite());
          if (digest != null &&
              (await sha256.bind(staged.openRead()).first).toString() !=
                  digest) {
            throw FormatException('Damaged attachment: $name');
          }
          await staged.copy(file.path);
        } finally {
          await temp.delete(recursive: true);
        }
      }

      // Restore profile avatar photo if backed up.
      final avatarDesc = decoded['profileAvatarAttachment'] as String?;
      if (avatarDesc != null && avatarDesc.isNotEmpty) {
        final parts = avatarDesc.split(':');
        if (parts.length == 3) {
          final avatarFileId = parts[0];
          final avatarDigest = parts[1];
          final ext = parts[2];
          final avatarsDir = Directory('${docs.path}/avatars');
          await avatarsDir.create(recursive: true);
          final destFile = File('${avatarsDir.path}/avatar_$owner.$ext');
          final response = await api.files.get(
            avatarFileId,
            downloadOptions: drive.DownloadOptions.fullMedia,
          ) as drive.Media;
          final temp = await Directory.systemTemp.createTemp('avatar-restore-');
          try {
            final staged = File('${temp.path}/avatar.$ext');
            await response.stream.pipe(staged.openWrite());
            if ((await sha256.bind(staged.openRead()).first).toString() !=
                avatarDigest) {
              throw const FormatException('Damaged profile avatar attachment.');
            }
            await staged.copy(destFile.path);
            decoded['restoredAvatarPath'] = destFile.path;
          } finally {
            await temp.delete(recursive: true);
          }
        }
      }
    }
    return restoreRecords(db, docs, owner, decoded);
  }

  static Future<int> restoreRecords(
    AppDatabase db,
    Directory docs,
    String owner,
    Map<String, dynamic> snapshot,
  ) async {
    final tables = snapshot['tables'] as Map<String, dynamic>;
    final restored = await db.transaction(() async {
      var count = 0;
      for (final table in _sqlTables) {
        final allowed = (await db.customSelect('PRAGMA table_info($table)').get())
            .map((r) => r.read<String>('name'))
            .toSet();
        for (final raw in tables[table] as List? ?? []) {
          final row = Map<String, dynamic>.from(raw as Map);
          if (row.isEmpty ||
              !row.keys.every(allowed.contains) ||
              row['id'] is! String) {
            throw FormatException('Invalid record in $table');
          }
          if (table != 'profiles') {
            final existing = await db.customSelect(
              'SELECT user_id FROM $table WHERE id = ?',
              variables: [Variable.withString(row['id'] as String)],
            ).getSingleOrNull();
            if (existing != null && existing.read<String>('user_id') != owner) {
              throw StateError(
                'A restored record belongs to another local journal.',
              );
            }
          }
          if (table == 'private_letters' &&
              row['user_id'] != owner &&
              (row['is_encrypted'] == 1 || row['is_encrypted'] == true) &&
              row['content'] != null) {
            final plain = LetterCipher.decrypt(
              row['content'] as String,
              row['user_id'] as String,
            );
            if (plain == null) {
              throw const FormatException('Could not restore a sealed letter.');
            }
            row['content'] = LetterCipher.encrypt(plain, owner);
          }
          row[table == 'profiles' ? 'id' : 'user_id'] = owner;
          final cols = row.keys.toList();
          await db.customInsert(
            'INSERT OR REPLACE INTO $table (${cols.join(', ')}) VALUES (${List.filled(cols.length, '?').join(', ')})',
            variables: cols.map((c) => _toVariable(row[c])).toList(),
          );
          count++;
        }
      }
      return count;
    });

    final keepsakes = snapshot['keepsakes'] as Map<String, dynamic>? ?? {};
    for (final name in _keepsakeFiles.where(keepsakes.containsKey)) {
      final file = File('${docs.path}/$name');
      final current = await file.exists()
          ? jsonDecode(await file.readAsString()) as List
          : [];
      final items = {for (final row in current) row['id']: row};
      for (final raw in keepsakes[name] as List) {
        final row = Map<String, dynamic>.from(raw as Map);
        if (row.containsKey('userId')) row['userId'] = owner;
        items[row['id']] = row;
      }
      final staged = File('${file.path}.restoring');
      await staged.writeAsString(jsonEncode(items.values.toList()), flush: true);
      await staged.rename(file.path);
    }

    if (snapshot['relationships'] is Map) {
      final relFile = File('${docs.path}/$_relationshipFile');
      final current = await relFile.exists()
          ? (jsonDecode(await relFile.readAsString()) as Map<String, dynamic>)
          : <String, dynamic>{};
      final incoming = Map<String, dynamic>.from(snapshot['relationships'] as Map);
      current.addAll(incoming);
      final staged = File('${relFile.path}.restoring');
      await staged.writeAsString(jsonEncode(current), flush: true);
      await staged.rename(relFile.path);
    }

    final prefs = await SharedPreferences.getInstance();
    final portable = snapshot['prefs'] as Map<String, dynamic>? ?? {};
    for (final key in _portablePreferences) {
      if (portable[key] is String) {
        await prefs.setString(key, portable[key] as String);
      }
    }

    // Restore portable booleans & Gratitude Jar 75% milestone flags.
    final boolPrefs = snapshot['boolPrefs'] as Map<String, dynamic>? ?? {};
    for (final entry in boolPrefs.entries) {
      if ((_portableBoolPreferences.contains(entry.key) ||
              entry.key.startsWith(_jar75FlourishPrefix)) &&
          entry.value is bool) {
        await prefs.setBool(entry.key, entry.value as bool);
      }
    }

    // Restore favorited entries (merging cleanly with existing favorites).
    if (snapshot['favoriteEntries'] is List) {
      final mergedFavs = <String>{
        ...(prefs.getStringList(_favoritesPrefKey) ?? const <String>[]),
        for (final id in snapshot['favoriteEntries'] as List<dynamic>)
          if (id is String && id.isNotEmpty) id,
      };
      await prefs.setStringList(_favoritesPrefKey, mergedFavs.toList());
    }

    // Restore wax-seal stamps on entries & letters.
    final stamps = snapshot['stamps'] as Map<String, dynamic>? ?? {};
    for (final entry in stamps.entries) {
      if ((entry.key.startsWith(_entryStampPrefix) ||
              entry.key.startsWith(_letterStampPrefix)) &&
          entry.value is String) {
        await prefs.setString(entry.key, entry.value as String);
      }
    }
    StampService.instance.resetCache();

    // Restore map footsteps (merging by entryId with any existing footsteps).
    if (snapshot['footsteps'] is List) {
      final existingRaw = prefs.getString(_footstepsPrefKey);
      final mergedByEntry = <String, dynamic>{};
      if (existingRaw != null && existingRaw.isNotEmpty) {
        try {
          for (final item in jsonDecode(existingRaw) as List<dynamic>) {
            if (item is Map && item['entryId'] is String) {
              mergedByEntry[item['entryId'] as String] = item;
            }
          }
        } catch (_) {}
      }
      for (final item in snapshot['footsteps'] as List<dynamic>) {
        if (item is Map && item['entryId'] is String) {
          mergedByEntry[item['entryId'] as String] = item;
        }
      }
      await prefs.setString(
        _footstepsPrefKey,
        jsonEncode(mergedByEntry.values.toList()),
      );
      FootstepService.instance.resetCache();
    }

    // Restore local profile metadata & avatar binding for the active owner.
    if (snapshot['localProfile'] is Map) {
      final restoredProfile =
          Map<String, dynamic>.from(snapshot['localProfile'] as Map);
      restoredProfile['id'] = owner;
      final restoredAvatarPath = snapshot['restoredAvatarPath'] as String?;
      if (restoredAvatarPath != null && restoredAvatarPath.isNotEmpty) {
        restoredProfile['avatar_url'] = restoredAvatarPath;
        await prefs.setString(
          'dear_diary.profile.avatar_url_$owner',
          restoredAvatarPath,
        );
        await prefs.setString(
          'dear_diary.profile.local_avatar_$owner',
          restoredAvatarPath,
        );
      } else {
        final rawAvatar = restoredProfile['avatar_url'] as String?;
        if (rawAvatar != null &&
            !rawAvatar.startsWith('http://') &&
            !rawAvatar.startsWith('https://') &&
            !File(rawAvatar).existsSync()) {
          restoredProfile['avatar_url'] = null;
        }
      }
      await prefs.setString(_localProfilePrefKey, jsonEncode(restoredProfile));
    } else if ((tables['profiles'] as List?)?.isNotEmpty == true) {
      final sqlProfile =
          Map<String, dynamic>.from((tables['profiles'] as List).first as Map);
      final fallbackProfile = <String, dynamic>{
        'id': owner,
        'display_name': sqlProfile['display_name'] ?? 'My journal',
        'avatar_url': snapshot['restoredAvatarPath'] ?? sqlProfile['avatar_url'],
        'bio': sqlProfile['bio'],
        'caption': sqlProfile['caption'],
        'location': sqlProfile['location'],
        'writing_style': sqlProfile['writing_style'],
      };
      await prefs.setString(_localProfilePrefKey, jsonEncode(fallbackProfile));
    }

    return restored;
  }

  static Variable<Object> _toVariable(Object? value) {
    if (value == null) return const Variable<Object>(null);
    if (value is int) return Variable<int>(value);
    if (value is double) return Variable<double>(value);
    if (value is bool) return Variable<bool>(value);
    return Variable<String>(value.toString());
  }
}
