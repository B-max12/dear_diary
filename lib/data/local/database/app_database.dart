import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import 'tables/ai_tables.dart';
import 'tables/core_tables.dart';
import 'tables/diary_tables.dart';
import 'tables/private_letters_table.dart';
import 'tables/profiles_table.dart';
import 'tables/reflection_tables.dart';
import 'tables/routine_tables.dart';

import '../../../core/utils/app_uuid.dart';

// Re-export tables so consumers only import app_database.dart.
export 'tables/ai_tables.dart';
export 'tables/core_tables.dart';
export 'tables/diary_tables.dart';
export 'tables/private_letters_table.dart';
export 'tables/profiles_table.dart';
export 'tables/reflection_tables.dart';
export 'tables/routine_tables.dart';

part 'app_database.g.dart';

/// Local SQLite database — the offline-first source of truth.
///
/// Schema v2 (Task 03): full foundation schema, matching the cloud
/// Postgres schema (supabase/migrations/0002_database_foundation.sql).
@DriftDatabase(tables: [
  Profiles,
  Categories,
  Moods,
  DiaryEntries,
  EntryBlocks,
  Media,
  RoutineTasks,
  RoutineCompletions,
  DailyReflections,
  QuranReflections,
  PhilosopherQuotes,
  DailyPuzzles,
  QuranVerses,
  AiConversations,
  AiMessages,
  AiSummaries,
  AiInsights,
  Embeddings,
  PrivateLetters,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection()) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  /// Constructor used by tests (in-memory database).
  AppDatabase.forTesting(super.executor) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // v1 (Task 01) had an empty schema — create everything.
            // Existing local data (none in v1) is preserved.
            await m.createAll();
          }
        },
        beforeOpen: (details) async {
          await _repairCorruptedMoodAndCategoryUuids();
        },
      );

  Future<void> _repairCorruptedMoodAndCategoryUuids() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('uuid_repair_v1_done') == true) return;

      final entries = await (select(diaryEntries)).get();
      for (final row in entries) {
        var needsUpdate = false;
        String? fixedMoodId = row.moodId;
        String? fixedCategoryId = row.categoryId;

        if (row.moodId != null && !AppUuid.isValid(row.moodId)) {
          needsUpdate = true;
          final moodMatch = await (select(moods)
                ..where((m) => m.name.equals(row.moodId!)))
              .getSingleOrNull();
          fixedMoodId = moodMatch?.id;
        }

        if (row.categoryId != null && !AppUuid.isValid(row.categoryId)) {
          needsUpdate = true;
          final catMatch = await (select(categories)
                ..where((c) => c.name.equals(row.categoryId!)))
              .getSingleOrNull();
          fixedCategoryId = catMatch?.id;
        }

        if (needsUpdate) {
          await (update(diaryEntries)..where((t) => t.id.equals(row.id))).write(
            DiaryEntriesCompanion(
              moodId: Value(fixedMoodId),
              categoryId: Value(fixedCategoryId),
              syncStatus: const Value(AppConstants.syncStatusPending),
            ),
          );
        }
      }
      await prefs.setBool('uuid_repair_v1_done', true);
    } catch (_) {
      // Safe fallback if tables are being created for the first time
    }
  }

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'dear_diary');
  }
}
