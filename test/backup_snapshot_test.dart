import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dear_diary/data/local/database/app_database.dart';
import 'package:dear_diary/services/google/google_drive_backup_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('snapshot scopes owners and restores keepsakes on a fresh device', () async {
    SharedPreferences.setMockInitialValues({});
    final source = AppDatabase.forTesting(NativeDatabase.memory());
    final target = AppDatabase.forTesting(NativeDatabase.memory());
    final directory = await Directory.systemTemp.createTemp('diary-backup-test');
    addTearDown(() async {
      await source.close();
      await target.close();
      await directory.delete(recursive: true);
    });
    await source.customStatement("INSERT INTO diary_entries (id,user_id,entry_date,content) VALUES ('a','owner','2026-11-29','Keep me'),('b','other','2026-11-29','Private')");
    await File('${directory.path}/time_capsules.json').writeAsString(jsonEncode([
      {'id':'capsule','userId':'owner','content':'Future letter'},
      {'id':'other-capsule','userId':'other','content':'Other letter'}
    ]));
    final snapshot = await GoogleDriveBackupService.buildSnapshot(source, directory, 'owner');
    expect((snapshot['tables']['diary_entries'] as List).length, 1);
    expect((snapshot['keepsakes']['time_capsules.json'] as List).length, 1);
    await GoogleDriveBackupService.restoreRecords(target, directory, 'new-owner', snapshot);
    final rows = await target.customSelect('SELECT user_id,content FROM diary_entries').get();
    expect(rows.single.data['user_id'], 'new-owner');
    expect(rows.single.data['content'], 'Keep me');
  });
}
