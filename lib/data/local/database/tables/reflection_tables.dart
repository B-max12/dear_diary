import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// User responses to philosopher quotes and puzzles (spec §35, §37).
@TableIndex(name: 'idx_daily_reflections_user_date', columns: {#userId, #reflectionDate})
class DailyReflections extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  /// ISO yyyy-MM-dd.
  TextColumn get reflectionDate => text()();
  /// 'philosopher' | 'puzzle'
  TextColumn get reflectionType => text()();
  /// References philosopher_quotes / daily_puzzles.
  TextColumn get contentId => text().nullable()();
  TextColumn get response => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// User reflections on Quran verses (spec §38) — one per day.
@TableIndex(name: 'idx_quran_reflections_user_date', columns: {#userId, #reflectionDate})
class QuranReflections extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  /// ISO yyyy-MM-dd.
  TextColumn get reflectionDate => text()();
  TextColumn get verseId => text().nullable()();
  TextColumn get response => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// ── Global content (read-only locally; seeded in Task 15) ──────

class PhilosopherQuotes extends Table {
  TextColumn get id => text()();
  TextColumn get quote => text()();
  TextColumn get author => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class DailyPuzzles extends Table {
  TextColumn get id => text()();
  TextColumn get puzzle => text()();
  TextColumn get answer => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Verified Quran verses — NEVER AI-generated (spec §38).
class QuranVerses extends Table {
  TextColumn get id => text()();
  IntColumn get surahNumber => integer()();
  TextColumn get surahName => text()();
  IntColumn get ayahNumber => integer()();
  TextColumn get arabicText => text()();
  TextColumn get translation => text()();
  TextColumn get translator => text()();
  TextColumn get source => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
