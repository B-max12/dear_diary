import '../entities/calendar_day.dart';
import '../entities/diary_entry.dart';
import '../entities/diary_entry_patch.dart';
import '../entities/diary_search_query.dart';

/// Contract for diary entry storage (create / get / update / delete /
/// watch / search / sync). Implementations are LOCAL-FIRST: every
/// method reads/writes local SQLite immediately and NEVER requires
/// internet.
abstract interface class DiaryRepository {
  Future<DiaryEntry> create({
    required DateTime entryDate,
    String? title,
    String? categoryId,
    String? moodId,
    String content = '',
  });

  Future<DiaryEntry?> getById(String id);

  Future<List<DiaryEntry>> getByDate(DateTime date);

  Future<List<DiaryEntry>> getAll();

  /// Updates only the fields present in [patch]:
  ///  - absent  → unchanged
  ///  - set     → new value
  ///  - clear   → set to NULL (e.g. remove category/mood)
  /// An empty patch is a no-op. Returns the updated entry.
  Future<DiaryEntry> update(String id, DiaryEntryPatch patch);

  /// Soft-delete: hidden immediately, row kept (Trash/restore later),
  /// deletion synced like any other change.
  Future<void> delete(String id);

  Stream<List<DiaryEntry>> watchByDate(DateTime date);

  Stream<List<DiaryEntry>> watchAll();

  /// Lightweight per-day aggregates for one month (spec §103).
  Stream<List<CalendarDay>> watchCalendarMonth(int year, int month);

  /// Entries with entry_date within [from]–[to] (inclusive), oldest first.
  /// Used by AI analysis (Task 20) — retrieves only the relevant period.
  Future<List<DiaryEntry>> getBetweenDates(DateTime from, DateTime to);

  /// Keyword + filter search over the diary (spec §12, §65, §66).
  /// Runs entirely against the local database — works offline. An empty
  /// query returns nothing (never a full-table listing).
  Future<List<DiaryEntry>> search(DiarySearchQuery query);

  Future<void> sync();

  /// Pulls cloud entries for the current user into local database.
  Future<int> pull();

  /// Restores a soft-deleted entry (clears deletedAt — spec §83).
  Future<void> restore(String id);

  /// HARD delete: entry + blocks + embeddings + media references.
  /// IRREVERSIBLE — only call after double confirmation (spec §50).
  Future<void> permanentlyDelete(String id);

  /// All soft-deleted entries (trash), newest deleted first (spec §83).
  Stream<List<DiaryEntry>> watchTrash();

  /// A specific soft-deleted entry (for restore preview).
  Future<DiaryEntry?> getDeletedById(String id);
}


