import '../entities/category.dart';
import '../entities/mood.dart';

/// Contract for category & mood storage.
///
/// Defaults are seeded once (Task 05) and are IMMUTABLE. Custom items
/// support full CRUD with soft deletion — deleting never orphans diary
/// entries (they keep resolving the name; only pickers exclude it).
abstract interface class LookupRepository {
  /// Idempotently ensures default categories & moods exist for [userId]
  /// (deterministic ids → identical on every device).
  Future<void> ensureDefaultsFor(String userId);

  // ── Reads (active only — for pickers) ─────────────────────────

  Stream<List<Category>> watchCategories();

  Stream<List<Mood>> watchMoods();

  Future<List<Category>> getCategories();

  Future<List<Mood>> getMoods();

  // ── Reads (including soft-deleted — for display resolution) ──

  Stream<List<Category>> watchCategoriesIncludingDeleted();

  Stream<List<Mood>> watchMoodsIncludingDeleted();

  // ── Category CRUD (customs only) ──────────────────────────────

  /// Creates a custom category. Throws [ValidationFailure] on empty or
  /// duplicate active names (case-insensitive).
  Future<Category> createCategory({
    required String name,
    String? icon,
    String? color,
  });

  /// Renames a custom category. Defaults are protected.
  Future<Category> renameCategory(String id, String newName);

  /// Soft-deletes a custom category. Entries keep their reference.
  Future<void> deleteCategory(String id);

  /// Non-deleted entries currently using this category.
  Future<int> entryCountForCategory(String categoryId);

  // ── Mood CRUD (customs only) ──────────────────────────────────

  Future<Mood> createMood({required String name, required String icon});

  Future<Mood> renameMood(String id, String newName, String newIcon);

  Future<void> deleteMood(String id);

  Future<int> entryCountForMood(String moodId);
}
