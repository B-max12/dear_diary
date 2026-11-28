import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// Diary entries — multiple entries per day allowed (spec §11).
/// `entryDate` is ISO 'yyyy-MM-dd' text (see DateIso).
/// `content` is a plain-text mirror of entry_blocks (search + word count).
@TableIndex(name: 'idx_diary_entries_user_date', columns: {#userId, #entryDate})
class DiaryEntries extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get entryDate => text()(); // ISO yyyy-MM-dd
  TextColumn get title => text().nullable()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get moodId => text().nullable()();
  TextColumn get content => text().withDefault(const Constant(''))();
  IntColumn get wordCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Structured document blocks for rich content (spec §59).
/// blockType: text | heading | image | audio | quote | divider
/// NOTE: no SQL-level FK locally — repository layer enforces integrity
/// so offline sync can insert rows in any order (see Task 03 assumptions).
@TableIndex(name: 'idx_entry_blocks_entry', columns: {#entryId})
class EntryBlocks extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get entryId => text()();
  TextColumn get blockType => text()();
  IntColumn get position => integer().withDefault(const Constant(0))();
  TextColumn get content => text().nullable()();
  /// JSON object stored as text (mirrors Postgres jsonb).
  TextColumn get metadata => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Media references — actual files live in Supabase Storage (Tasks 10/11).
@DataClassName('MediaItem')
@TableIndex(name: 'idx_media_user', columns: {#userId})
class Media extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get entryId => text().nullable()();
  /// 'photo' | 'audio'
  TextColumn get type => text()();
  TextColumn get storagePath => text()();
  TextColumn get thumbnailPath => text().nullable()();
  TextColumn get mimeType => text().nullable()();
  IntColumn get sizeBytes => integer().nullable()();
  IntColumn get durationSeconds => integer().nullable()();
  TextColumn get caption => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
