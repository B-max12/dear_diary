import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/data/local/database/app_database.dart';

void main() {
  test('local database initializes and responds', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final rows = await db.customSelect('SELECT 1 AS ok').get();
    expect(rows.first.data['ok'], 1);
  });

  test('schema version is 2 (Task 03 foundation)', () {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    expect(db.schemaVersion, 2);
  });
}
