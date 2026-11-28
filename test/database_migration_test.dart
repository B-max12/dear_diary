import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'package:dear_diary/data/local/database/app_database.dart';

void main() {
  test('upgrades a v1 (Task 01) database to v2 without losing data', () async {
    final dir = await Directory.systemTemp.createTemp('dear_diary_migration');
    final file = File('${dir.path}/db.sqlite');

    // Simulate the Task 01 database: empty schema, user_version = 1,
    // plus a leftover table to prove migrations preserve data.
    final raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 1;');
    raw.execute('CREATE TABLE v1_marker (id INTEGER PRIMARY KEY);');
    raw.execute('INSERT INTO v1_marker (id) VALUES (42);');
    raw.close();

    final db = AppDatabase.forTesting(
      LazyDatabase(() async => NativeDatabase(file)),
    );
    addTearDown(db.close);

    // Opening the database triggers the v1 → v2 migration.
    final rows = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
    ).get();
    final names = rows.map((r) => r.read<String>('name')).toSet();

    expect(
      names,
      containsAll([
        'profiles',
        'categories',
        'moods',
        'diary_entries',
        'entry_blocks',
        'media',
        'routine_tasks',
        'routine_completions',
        'daily_reflections',
        'quran_reflections',
        'philosopher_quotes',
        'daily_puzzles',
        'quran_verses',
        'ai_conversations',
        'ai_messages',
        'ai_summaries',
        'ai_insights',
        'embeddings',
        'private_letters',
      ]),
    );

    // Pre-existing local data survives the migration.
    final marker = await db.customSelect('SELECT id FROM v1_marker').get();
    expect(marker.single.read<int>('id'), 42);

    expect(db.schemaVersion, 2);
  });
}
