import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/diary_entry.dart';
import 'diary_screen_providers.dart';

/// Provider returning diary entries that occurred on today's calendar date in previous years.
final onThisDayMemoriesProvider =
    Provider.autoDispose<List<DiaryEntry>>((ref) {
  final entriesAsync = ref.watch(allEntriesProvider);
  final entries = entriesAsync.value ?? [];
  final now = DateTime.now();

  final memories = entries.where((e) {
    if (e.deletedAt != null) return false;
    return e.entryDate.month == now.month &&
        e.entryDate.day == now.day &&
        e.entryDate.year < now.year;
  }).toList();

  // Sort newest year first (e.g. 1 year ago before 3 years ago)
  memories.sort((a, b) => b.entryDate.year.compareTo(a.entryDate.year));
  return memories;
});
