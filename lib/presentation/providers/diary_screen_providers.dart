import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/category.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/mood.dart';
import 'diary_providers.dart';
import 'lookup_providers.dart';
import 'session_provider.dart';

/// Today's entries (multiple per day allowed — spec §11).
final todayEntriesProvider =
    StreamProvider.autoDispose<List<DiaryEntry>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(diaryRepositoryProvider).watchByDate(DateTime.now());
});

/// All entries (newest date first).
final allEntriesProvider =
    StreamProvider.autoDispose<List<DiaryEntry>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(diaryRepositoryProvider).watchAll();
});

/// Active categories — for PICKERS (never offer soft-deleted items).
final categoriesProvider =
    StreamProvider.autoDispose<List<Category>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(lookupRepositoryProvider).watchCategories();
});

/// Active moods — for PICKERS.
final moodsProvider = StreamProvider.autoDispose<List<Mood>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(lookupRepositoryProvider).watchMoods();
});

/// Categories INCLUDING soft-deleted ones — for DISPLAY resolution on
/// entries (Task 07: deleting a category never orphans an entry's label;
/// old entries keep showing the name).
final displayCategoriesProvider =
    StreamProvider.autoDispose<List<Category>>((ref) {
  ref.watch(sessionProvider);
  return ref
      .watch(lookupRepositoryProvider)
      .watchCategoriesIncludingDeleted();
});

/// Moods including soft-deleted ones — for display resolution.
final displayMoodsProvider = StreamProvider.autoDispose<List<Mood>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(lookupRepositoryProvider).watchMoodsIncludingDeleted();
});

/// Soft-deleted entries (trash — spec §83, Task 23).
final trashEntriesProvider =
    StreamProvider.autoDispose<List<DiaryEntry>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(diaryRepositoryProvider).watchTrash();
});

