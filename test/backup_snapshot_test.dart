import 'dart:convert';
import 'dart:io';

import 'package:dear_diary/data/local/database/app_database.dart';
import 'package:dear_diary/services/google/google_drive_backup_service.dart';
import 'package:dear_diary/services/location/footstep_service.dart';
import 'package:dear_diary/services/security/stamp_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'snapshot scopes owners and restores full entry details, mood, photo, footsteps, wax seals & profile on a fresh device',
    () async {
      SharedPreferences.setMockInitialValues({
        'dear_diary.local_profile': jsonEncode({
          'id': 'owner',
          'display_name': 'Awab Hammad',
          'bio': 'Keeper of memories',
        }),
        'dear_diary_stamp_entry_entry-1': jsonEncode({
          'stampedAt': '2026-11-30T01:00:00.000Z',
          'motif': 'royalCrown',
          'waxColor': 'crimson',
          'initials': 'AH',
        }),
        'dear_diary_stamp_entry_other-entry': jsonEncode({
          'stampedAt': '2026-11-30T01:00:00.000Z',
          'motif': 'quillInk',
          'waxColor': 'gold',
          'initials': 'XX',
        }),
        'dear_diary_footsteps': jsonEncode([
          {
            'entryId': 'entry-1',
            'placeName': 'Lahore Fort',
            'latitude': 31.5880,
            'longitude': 74.3107,
            'entryDate': '2026-11-29T00:00:00.000Z',
            'entryTitle': 'Evening Walk',
            'snippet': 'Keep me',
          },
          {
            'entryId': 'other-entry',
            'placeName': 'Other Place',
            'latitude': 10.0,
            'longitude': 20.0,
            'entryDate': '2026-11-29T00:00:00.000Z',
            'entryTitle': 'Private',
            'snippet': 'Private',
          },
        ]),
      });

      FootstepService.instance.resetCache();
      StampService.instance.resetCache();

      final source = AppDatabase.forTesting(NativeDatabase.memory());
      final target = AppDatabase.forTesting(NativeDatabase.memory());
      final directory =
          await Directory.systemTemp.createTemp('diary-backup-test');
      addTearDown(() async {
        await source.close();
        await target.close();
        await directory.delete(recursive: true);
      });

      await source.customStatement(
        "INSERT INTO moods (id,user_id,name,icon) VALUES ('mood-1','owner','Grateful','🙏')",
      );
      await source.customStatement(
        "INSERT INTO categories (id,user_id,name,color) VALUES ('cat-1','owner','Travel','#3E7B52')",
      );
      await source.customStatement(
        "INSERT INTO diary_entries (id,user_id,entry_date,title,content,mood_id,category_id) "
        "VALUES ('entry-1','owner','2026-11-29','Evening Walk','Keep me','mood-1','cat-1'),"
        "('other-entry','other','2026-11-29','Secret','Private',NULL,NULL)",
      );
      await source.customStatement(
        "INSERT INTO media (id,user_id,entry_id,type,storage_path,thumbnail_path) "
        "VALUES ('media-1','owner','entry-1','photo','owner/media-1.jpg','owner/media-1_thumb.jpg')",
      );

      await File('${directory.path}/time_capsules.json').writeAsString(
        jsonEncode([
          {'id': 'capsule', 'userId': 'owner', 'content': 'Future letter'},
          {'id': 'other-capsule', 'userId': 'other', 'content': 'Other letter'},
        ]),
      );

      final snapshot = await GoogleDriveBackupService.buildSnapshot(
        source,
        directory,
        'owner',
      );
      expect((snapshot['tables']['diary_entries'] as List).length, 1);
      expect((snapshot['keepsakes']['time_capsules.json'] as List).length, 1);
      expect((snapshot['footsteps'] as List).length, 1);
      expect(
        (snapshot['stamps'] as Map).keys.toList(),
        ['dear_diary_stamp_entry_entry-1'],
      );

      // Simulate fresh device with empty SharedPreferences and a new owner ID.
      SharedPreferences.setMockInitialValues({});
      FootstepService.instance.resetCache();
      StampService.instance.resetCache();

      snapshot['restoredAvatarPath'] =
          '${directory.path}/avatars/avatar_new-owner.jpg';
      await Directory('${directory.path}/avatars').create(recursive: true);
      await File('${directory.path}/avatars/avatar_new-owner.jpg')
          .writeAsBytes([1, 2, 3]);

      await GoogleDriveBackupService.restoreRecords(
        target,
        directory,
        'new-owner',
        snapshot,
      );

      final rows = await target
          .customSelect(
            'SELECT user_id,title,content,mood_id,category_id FROM diary_entries',
          )
          .get();
      expect(rows.single.data['user_id'], 'new-owner');
      expect(rows.single.data['title'], 'Evening Walk');
      expect(rows.single.data['content'], 'Keep me');
      expect(rows.single.data['mood_id'], 'mood-1');
      expect(rows.single.data['category_id'], 'cat-1');

      final footstep =
          await FootstepService.instance.getFootstepForEntry('entry-1');
      expect(footstep?.placeName, 'Lahore Fort');
      expect(
        await FootstepService.instance.getFootstepForEntry('other-entry'),
        isNull,
      );

      final stamp = await StampService.instance.getEntryStamp('entry-1');
      expect(stamp?.initials, 'AH');
      expect(stamp?.motif, 'royalCrown');
      expect(
        await StampService.instance.isEntryStamped('other-entry'),
        isFalse,
      );

      final prefs = await SharedPreferences.getInstance();
      final restoredProfile = jsonDecode(
        prefs.getString('dear_diary.local_profile')!,
      ) as Map<String, dynamic>;
      expect(restoredProfile['id'], 'new-owner');
      expect(restoredProfile['display_name'], 'Awab Hammad');
      expect(
        restoredProfile['avatar_url'],
        '${directory.path}/avatars/avatar_new-owner.jpg',
      );
    },
  );
}
