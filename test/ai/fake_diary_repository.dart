import 'dart:async';
import 'package:dear_diary/domain/entities/calendar_day.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/entities/diary_entry_patch.dart';
import 'package:dear_diary/domain/entities/diary_search_query.dart';
import 'package:dear_diary/domain/repositories/diary_repository.dart';

/// Lightweight in-memory fake repository for AI service testing.
class FakeDiaryRepository implements DiaryRepository {
  final Map<String, DiaryEntry> entries = {};
  final Set<String> trashedIds = {};
  final Set<String> hardDeletedIds = {};

  void seed(List<DiaryEntry> initial) {
    for (final e in initial) {
      entries[e.id] = e;
    }
  }

  @override
  Future<DiaryEntry> create({
    required DateTime entryDate,
    String? title,
    String? categoryId,
    String? moodId,
    String content = '',
  }) async {
    final entry = DiaryEntry(
      id: 'entry_${entries.length + 1}',
      userId: 'test_user',
      entryDate: entryDate,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      title: title,
      categoryId: categoryId,
      moodId: moodId,
      content: content,
      wordCount: content.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length,
    );
    entries[entry.id] = entry;
    return entry;
  }

  @override
  Future<DiaryEntry?> getById(String id) async {
    if (trashedIds.contains(id)) return null;
    return entries[id];
  }

  @override
  Future<DiaryEntry?> getDeletedById(String id) async {
    if (trashedIds.contains(id)) return entries[id];
    return null;
  }

  @override
  Future<List<DiaryEntry>> getByDate(DateTime date) async {
    return entries.values.where((e) {
      return e.entryDate.year == date.year &&
          e.entryDate.month == date.month &&
          e.entryDate.day == date.day &&
          !trashedIds.contains(e.id);
    }).toList();
  }

  @override
  Future<List<DiaryEntry>> getAll() async {
    return entries.values.where((e) => !trashedIds.contains(e.id)).toList();
  }

  @override
  Future<List<DiaryEntry>> getBetweenDates(DateTime from, DateTime to) async {
    return entries.values.where((e) {
      final date = e.entryDate;
      return (date.isAfter(from.subtract(const Duration(days: 1))) &&
              date.isBefore(to.add(const Duration(days: 1)))) &&
          !trashedIds.contains(e.id);
    }).toList();
  }

  @override
  Future<List<DiaryEntry>> search(DiarySearchQuery query) async {
    if (!query.hasTerm) return const [];
    final term = query.term.toLowerCase();
    return entries.values.where((e) {
      if (trashedIds.contains(e.id)) return false;
      final matchTitle = e.title?.toLowerCase().contains(term) ?? false;
      final matchContent = e.content.toLowerCase().contains(term);
      return matchTitle || matchContent;
    }).toList();
  }

  @override
  Future<DiaryEntry> update(String id, DiaryEntryPatch patch) async {
    final current = entries[id];
    if (current == null) throw StateError('Entry not found: $id');

    final updated = current.copyWith(
      title: patch.title.isSet ? patch.title.value : current.title,
      categoryId: patch.categoryId.isSet ? patch.categoryId.value : current.categoryId,
      moodId: patch.moodId.isSet ? patch.moodId.value : current.moodId,
      content: patch.content.isSet ? (patch.content.value ?? '') : current.content,
      updatedAt: DateTime.now(),
    );

    entries[id] = updated;
    return updated;
  }

  @override
  Future<void> delete(String id) async {
    trashedIds.add(id);
  }

  @override
  Future<void> restore(String id) async {
    trashedIds.remove(id);
  }

  @override
  Future<void> permanentlyDelete(String id) async {
    entries.remove(id);
    hardDeletedIds.add(id);
    trashedIds.remove(id);
  }

  @override
  Stream<List<DiaryEntry>> watchAll() => Stream.value(getAllSync());

  List<DiaryEntry> getAllSync() =>
      entries.values.where((e) => !trashedIds.contains(e.id)).toList();

  @override
  Stream<List<DiaryEntry>> watchByDate(DateTime date) =>
      Stream.value(entries.values.where((e) => e.entryDate == date && !trashedIds.contains(e.id)).toList());

  @override
  Stream<List<DiaryEntry>> watchTrash() =>
      Stream.value(entries.values.where((e) => trashedIds.contains(e.id)).toList());

  @override
  Stream<List<CalendarDay>> watchCalendarMonth(int year, int month) =>
      Stream.value(const []);

  @override
  Future<void> sync() async {}

  @override
  Future<int> pull() async => 0;
}
