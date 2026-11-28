import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/diary_search_query.dart';
import '../../../domain/entities/proposed_delete.dart';
import '../../../domain/repositories/diary_repository.dart';

/// Service for generating and executing safe destructive actions (Task 23).
/// Safe deletion rule: AI NEVER deletes entries directly.
/// It can only propose a deletion card that the user must explicitly confirm.
class DeleteToolsService {
  DeleteToolsService({
    required DiaryRepository diaryRepository,
  }) : _diaryRepo = diaryRepository;

  final DiaryRepository _diaryRepo;

  /// Checks if [text] is asking to delete or remove an entry.
  bool isDeleteRequest(String text) {
    final lower = text.toLowerCase();
    final deleteVerbs = RegExp(r'\b(delete|trash|remove|discard|erase)\b');
    final targetNouns = RegExp(r'\b(entry|diary|journal|post|note|page)\b');
    return deleteVerbs.hasMatch(lower) && targetNouns.hasMatch(lower);
  }

  /// Locates candidate entry and returns a [ProposedDelete] card for user confirmation.
  Future<ProposedDelete?> proposeDelete(
    String userMessage, {
    String? activeEntryId,
  }) async {
    DiaryEntry? target;

    if (activeEntryId != null && activeEntryId.isNotEmpty) {
      target = await _diaryRepo.getById(activeEntryId);
    }

    if (target == null) {
      // Try date parsing (e.g. 2026-09-15)
      final dateMatch = RegExp(r'\b(\d{4}-\d{2}-\d{2})\b').firstMatch(userMessage);
      if (dateMatch != null) {
        final parsed = DateTime.tryParse(dateMatch.group(1)!);
        if (parsed != null) {
          final entries = await _diaryRepo.getByDate(parsed);
          target = entries.firstOrNull;
        }
      }
    }

    if (target == null) {
      const stopWords = {'delete', 'trash', 'remove', 'entry', 'entries', 'diary', 'journal', 'with', 'from', 'about', 'this', 'that', 'please', 'have'};
      final words = userMessage
          .split(RegExp(r'\s+'))
          .map((w) => w.replaceAll(RegExp(r'[^\w]'), '').toLowerCase())
          .where((w) => w.length > 2 && !stopWords.contains(w))
          .toList();

      for (final word in words) {
        final entries = await _diaryRepo.search(DiarySearchQuery(term: word));
        if (entries.isNotEmpty) {
          target = entries.first;
          break;
        }
      }
    }

    if (target == null) return null;

    final dateStr = target.entryDate.toIso8601String().substring(0, 10);
    final preview = target.content.length <= 100
        ? target.content
        : '${target.content.substring(0, 100)}...';

    return ProposedDelete(
      entryId: target.id,
      entryDate: dateStr,
      entryTitle: target.title,
      contentPreview: preview,
    );
  }

  /// Soft deletes an entry to trash (reversible).
  Future<bool> moveToTrash(String entryId) async {
    try {
      await _diaryRepo.delete(entryId);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Restores a soft-deleted entry from trash.
  Future<bool> restoreFromTrash(String entryId) async {
    try {
      await _diaryRepo.restore(entryId);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Permanently removes entry from database.
  Future<bool> permanentlyDelete(String entryId) async {
    try {
      await _diaryRepo.permanentlyDelete(entryId);
      return true;
    } catch (_) {
      return false;
    }
  }
}
