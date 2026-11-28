import 'package:drift/drift.dart' show InsertMode, Value;

import '../../core/constants/app_constants.dart';
import '../../core/constants/default_lookups.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/deterministic_uuid.dart';
import '../../core/utils/session_reader.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/mood.dart';
import '../../domain/repositories/lookup_repository.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/lookup_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'lookup_mappers.dart';

/// Local-first implementation of [LookupRepository] + sync pusher & puller.
class LookupRepositoryImpl
    implements LookupRepository, SyncPusher, TablePuller {
  LookupRepositoryImpl({
    required LookupLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger;

  final LookupLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;

  // ── Seeding (Task 05) ─────────────────────────────────────────

  @override
  Future<void> ensureDefaultsFor(String userId) async {
    final now = DateTime.now();

    for (final (name, order) in DefaultLookups.categories) {
      await _local.insertCategory(
        local.CategoriesCompanion.insert(
          id: DeterministicUuid.v3('category', '$userId/$name'),
          userId: userId,
          name: name,
          isDefault: const Value(true),
          sortOrder: Value(order),
          createdAt: Value(now),
          updatedAt: Value(now),
          syncStatus: const Value(AppConstants.syncStatusPending),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }

    for (final (name, icon, order) in DefaultLookups.moods) {
      await _local.insertMood(
        local.MoodsCompanion.insert(
          id: DeterministicUuid.v3('mood', '$userId/$name'),
          userId: userId,
          name: name,
          icon: icon,
          isDefault: const Value(true),
          sortOrder: Value(order),
          createdAt: Value(now),
          updatedAt: Value(now),
          syncStatus: const Value(AppConstants.syncStatusPending),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }

    await _local.markDefaultCategoriesPending(userId);
    await _local.markDefaultMoodsPending(userId);

    _trigger.scheduleSync();
  }

  // ── Reads ─────────────────────────────────────────────────────

  @override
  Stream<List<Category>> watchCategories() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchCategories(userId)
        .map((rows) => rows.map(LookupMappers.toCategory).toList());
  }

  @override
  Stream<List<Mood>> watchMoods() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchMoods(userId)
        .map((rows) => rows.map(LookupMappers.toMood).toList());
  }

  @override
  Future<List<Category>> getCategories() async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    return (await _local.categories(userId))
        .map(LookupMappers.toCategory)
        .toList();
  }

  @override
  Future<List<Mood>> getMoods() async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    return (await _local.moods(userId)).map(LookupMappers.toMood).toList();
  }

  @override
  Stream<List<Category>> watchCategoriesIncludingDeleted() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchAllCategories(userId)
        .map((rows) => rows.map(LookupMappers.toCategory).toList());
  }

  @override
  Stream<List<Mood>> watchMoodsIncludingDeleted() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchAllMoods(userId)
        .map((rows) => rows.map(LookupMappers.toMood).toList());
  }

  // ── Category CRUD ─────────────────────────────────────────────

  @override
  Future<Category> createCategory({
    required String name,
    String? icon,
    String? color,
  }) async {
    final userId = _requireUserId();
    final trimmed = name.trim();
    _validateName(trimmed, 'Category');

    await _rejectDuplicateCategory(userId, trimmed);

    final now = DateTime.now();
    final id = AppUuid.generate();

    await _local.insertCategory(local.CategoriesCompanion.insert(
      id: id,
      userId: userId,
      name: trimmed,
      icon: Value(icon),
      color: Value(color),
      isDefault: const Value(false),
      sortOrder: const Value(100), // customs list after the defaults
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    _trigger.scheduleSync();
    return LookupMappers.toCategory((await _local.categoryById(id))!);
  }

  @override
  Future<Category> renameCategory(String id, String newName) async {
    final userId = _requireUserId();
    final trimmed = newName.trim();
    _validateName(trimmed, 'Category');

    final existing = await _local.categoryById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Category not found.');
    }
    if (existing.isDefault) {
      throw const ValidationFailure('Default categories cannot be renamed.');
    }
    if (trimmed.toLowerCase() == existing.name.toLowerCase()) {
      return LookupMappers.toCategory(existing); // no-op
    }

    await _rejectDuplicateCategory(userId, trimmed, exceptId: id);

    await _local.updateCategory(
      id,
      local.CategoriesCompanion(
        name: Value(trimmed),
        updatedAt: Value(DateTime.now()),
        syncStatus: Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();
    return LookupMappers.toCategory((await _local.categoryById(id))!);
  }

  @override
  Future<void> deleteCategory(String id) async {
    final existing = await _local.categoryById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Category not found.');
    }
    if (existing.isDefault) {
      throw const ValidationFailure('Default categories cannot be deleted.');
    }

    // SOFT DELETE: entries keep their reference; display resolution
    // (watchCategoriesIncludingDeleted) still finds the name.
    await _local.updateCategory(
      id,
      local.CategoriesCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        syncStatus: Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();
  }

  @override
  Future<int> entryCountForCategory(String categoryId) =>
      _local.entryCountForCategory(categoryId);

  // ── Mood CRUD ─────────────────────────────────────────────────

  @override
  Future<Mood> createMood({required String name, required String icon}) async {
    final userId = _requireUserId();
    final trimmed = name.trim();
    final emoji = icon.trim();
    _validateName(trimmed, 'Mood');
    if (emoji.isEmpty) {
      throw const ValidationFailure('Please choose an icon for this mood.');
    }

    await _rejectDuplicateMood(userId, trimmed);

    final now = DateTime.now();
    final id = AppUuid.generate();

    await _local.insertMood(local.MoodsCompanion.insert(
      id: id,
      userId: userId,
      name: trimmed,
      icon: emoji,
      isDefault: const Value(false),
      sortOrder: const Value(100),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    _trigger.scheduleSync();
    return LookupMappers.toMood((await _local.moodById(id))!);
  }

  @override
  Future<Mood> renameMood(String id, String newName, String newIcon) async {
    final userId = _requireUserId();
    final trimmed = newName.trim();
    final emoji = newIcon.trim();
    _validateName(trimmed, 'Mood');
    if (emoji.isEmpty) {
      throw const ValidationFailure('Please choose an icon for this mood.');
    }

    final existing = await _local.moodById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Mood not found.');
    }
    if (existing.isDefault) {
      throw const ValidationFailure('Default moods cannot be renamed.');
    }
    if (trimmed.toLowerCase() == existing.name.toLowerCase() &&
        emoji == existing.icon) {
      return LookupMappers.toMood(existing); // no-op
    }

    await _rejectDuplicateMood(userId, trimmed, exceptId: id);

    await _local.updateMood(
      id,
      local.MoodsCompanion(
        name: Value(trimmed),
        icon: Value(emoji),
        updatedAt: Value(DateTime.now()),
        syncStatus: Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();
    return LookupMappers.toMood((await _local.moodById(id))!);
  }

  @override
  Future<void> deleteMood(String id) async {
    final existing = await _local.moodById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Mood not found.');
    }
    if (existing.isDefault) {
      throw const ValidationFailure('Default moods cannot be deleted.');
    }

    await _local.updateMood(
      id,
      local.MoodsCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        syncStatus: Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();
  }

  @override
  Future<int> entryCountForMood(String moodId) =>
      _local.entryCountForMood(moodId);

  // ── Sync (SyncPusher) ─────────────────────────────────────────
  // Categories first, then moods — cloud FK order for entries.

  @override
  Future<int> pushPending() async {
    final userId = _session.currentUserId;
    if (userId == null) return 0;

    var pushed = 0;

    final categories = await _local.pendingCategories(userId);
    if (categories.isNotEmpty) {
      await _cloud.upsert(
        'categories',
        categories.map(LookupMappers.categoryCloudJson).toList(),
      );
      await _local.markCategoriesSynced(categories.map((c) => c.id).toList());
      pushed += categories.length;
    }

    final moods = await _local.pendingMoods(userId);
    if (moods.isNotEmpty) {
      await _cloud.upsert(
        'moods',
        moods.map(LookupMappers.moodCloudJson).toList(),
      );
      await _local.markMoodsSynced(moods.map((m) => m.id).toList());
      pushed += moods.length;
    }

    return pushed;
  }

  @override
  Future<int> pull() async {
    final userId = _session.currentUserId;
    if (userId == null || !_cloud.canSync) return 0;

    var pulled = 0;
    try {
      final catRows = await _cloud.fetchRows('categories', userId: userId);
      for (final row in catRows) {
        await _local.insertCategory(
          LookupMappers.categoryFromCloudJson(row),
          mode: InsertMode.insertOrReplace,
        );
      }
      pulled += catRows.length;

      final moodRows = await _cloud.fetchRows('moods', userId: userId);
      for (final row in moodRows) {
        await _local.insertMood(
          LookupMappers.moodFromCloudJson(row),
          mode: InsertMode.insertOrReplace,
        );
      }
      pulled += moodRows.length;
    } catch (_) {
      // Best-effort pull
    }
    return pulled;
  }

  // ── Validation helpers ────────────────────────────────────────

  void _validateName(String trimmed, String kind) {
    if (trimmed.isEmpty) {
      throw ValidationFailure('$kind name cannot be empty.');
    }
  }

  Future<void> _rejectDuplicateCategory(
    String userId,
    String name, {
    String? exceptId,
  }) async {
    // Case-insensitive local check (stricter than Postgres — safe
    // direction): users can never shadow an existing active name.
    final active = await _local.categories(userId);
    final lower = name.toLowerCase();
    for (final category in active) {
      if (category.name.toLowerCase() == lower && category.id != exceptId) {
        throw ValidationFailure(
            'A category named "$name" already exists.');
      }
    }
  }

  Future<void> _rejectDuplicateMood(
    String userId,
    String name, {
    String? exceptId,
  }) async {
    final active = await _local.moods(userId);
    final lower = name.toLowerCase();
    for (final mood in active) {
      if (mood.name.toLowerCase() == lower && mood.id != exceptId) {
        throw ValidationFailure('A mood named "$name" already exists.');
      }
    }
  }

  String _requireUserId() {
    final userId = _session.currentUserId;
    if (userId == null) {
      throw const AuthFailure('You must be signed in first.');
    }
    return userId;
  }
}
