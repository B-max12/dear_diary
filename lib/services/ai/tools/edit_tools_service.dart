import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/diary_entry_patch.dart';
import '../../../domain/entities/diary_search_query.dart';
import '../../../domain/entities/proposed_edit.dart';
import '../../../domain/repositories/diary_repository.dart';
import '../core/ai_service.dart';
import '../core/ai_types.dart';
import '../core/json_validator.dart';

/// Service for generating and executing AI proposed diary edits (Task 22).
/// Follows strict safety: AI can ONLY propose structured edits; the user must explicitly confirm.
class EditToolsService {
  EditToolsService({
    required AIService aiService,
    required DiaryRepository diaryRepository,
  })  : _aiService = aiService,
        _diaryRepo = diaryRepository;

  final AIService _aiService;
  final DiaryRepository _diaryRepo;

  /// Checks whether [text] expresses an intent to modify a diary entry.
  bool isEditRequest(String text) {
    final lower = text.toLowerCase();
    final editVerbs = RegExp(r'\b(edit|change|update|rename|append|rewrite|fix grammar|modify|add to)\b');
    final targetNouns = RegExp(r'\b(entry|title|mood|category|text|journal|content|note|thought)\b');
    return editVerbs.hasMatch(lower) && targetNouns.hasMatch(lower);
  }

  /// Parses an edit request and returns a structured [ProposedEdit] for user confirmation.
  Future<ProposedEdit?> proposeEdit(
    String userMessage, {
    String? activeEntryId,
  }) async {
    DiaryEntry? targetEntry;

    if (activeEntryId != null && activeEntryId.isNotEmpty) {
      targetEntry = await _diaryRepo.getById(activeEntryId);
    }

    // If no active entry specified, retrieve candidate entries
    if (targetEntry == null) {
      final candidates = await _findCandidateEntries(userMessage);
      if (candidates.length == 1) {
        targetEntry = candidates.first;
      } else if (candidates.isEmpty) {
        // Fallback to most recent entry
        final all = await _diaryRepo.getAll();
        targetEntry = all.firstOrNull;
      } else {
        // Best match
        targetEntry = candidates.first;
      }
    }

    if (targetEntry == null) return null;

    final systemPrompt = '''
You are an editor assistant for a personal diary app.
Analyze the user's edit request and the current entry content.
Determine the action:
- append: Add text to the end of the entry
- changeTitle: Change the entry title
- changeCategory: Change category
- changeMood: Change mood

Output strictly valid JSON:
{
  "action": "append|changeTitle|changeCategory|changeMood",
  "newValue": "the new text or title to apply",
  "explanation": "concise explanation of the change"
}
''';

    final prompt = '''
Current Entry:
- Date: ${targetEntry.entryDate.toIso8601String().substring(0, 10)}
- Title: ${targetEntry.title ?? 'Untitled'}
- Content:
${targetEntry.content}

User request:
"$userMessage"
''';

    try {
      final json = await _aiService.generateJSON(AIJsonRequest(
        prompt: prompt,
        task: AITask.reasoning,
        systemPrompt: systemPrompt,
        temperature: 0.1,
      ));

      final actionStr = JsonValidator.optionalString(json, 'action') ?? 'append';
      final action = _parseAction(actionStr);
      final newValue = JsonValidator.requireString(json, 'newValue');
      final explanation = JsonValidator.optionalString(json, 'explanation');

      return ProposedEdit(
        action: action,
        entryId: targetEntry.id,
        entryDate: targetEntry.entryDate.toIso8601String().substring(0, 10),
        entryTitle: targetEntry.title,
        newValue: newValue,
        explanation: explanation,
      );
    } catch (_) {
      // Fallback heuristics if AI call fails
      return _heuristicProposedEdit(userMessage, targetEntry);
    }
  }

  /// Applies a confirmed [ProposedEdit] to the local database.
  Future<bool> applyEdit(ProposedEdit edit) async {
    try {
      final current = await _diaryRepo.getById(edit.entryId);
      if (current == null) return false;

      DiaryEntryPatch patch;
      switch (edit.action) {
        case EditAction.append:
          final delimiter = current.content.trim().isEmpty ? '' : '\n\n';
          final newContent = '${current.content}$delimiter${edit.newValue.trim()}';
          patch = DiaryEntryPatch(content: FieldPatch.set(newContent));
          break;
        case EditAction.changeTitle:
          patch = DiaryEntryPatch(title: FieldPatch.set(edit.newValue.trim()));
          break;
        case EditAction.changeCategory:
          patch = DiaryEntryPatch(categoryId: FieldPatch.set(edit.newValue.trim()));
          break;
        case EditAction.changeMood:
          patch = DiaryEntryPatch(moodId: FieldPatch.set(edit.newValue.trim()));
          break;
      }

      await _diaryRepo.update(edit.entryId, patch);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<DiaryEntry>> _findCandidateEntries(String message) async {
    // Try to find a date in the message (e.g. 2026-09-15)
    final dateMatch = RegExp(r'\b(\d{4}-\d{2}-\d{2})\b').firstMatch(message);
    if (dateMatch != null) {
      final parsed = DateTime.tryParse(dateMatch.group(1)!);
      if (parsed != null) {
        final entries = await _diaryRepo.getByDate(parsed);
        if (entries.isNotEmpty) return entries;
      }
    }

    // Try keyword search
    const stopWords = {'edit', 'change', 'update', 'rename', 'append', 'entry', 'entries', 'diary', 'journal', 'with', 'from', 'about', 'this', 'that', 'please'};
    final words = message
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'[^\w]'), '').toLowerCase())
        .where((w) => w.length > 2 && !stopWords.contains(w))
        .toList();

    for (final word in words) {
      final entries = await _diaryRepo.search(DiarySearchQuery(term: word));
      if (entries.isNotEmpty) return entries;
    }

    return const [];
  }

  ProposedEdit? _heuristicProposedEdit(String userMessage, DiaryEntry target) {
    final lower = userMessage.toLowerCase();
    final dateStr = target.entryDate.toIso8601String().substring(0, 10);

    if (lower.contains('title')) {
      final quoted = RegExp(r'["\u201C]([^"\u201D]+)["\u201D]').firstMatch(userMessage);
      if (quoted != null) {
        return ProposedEdit(
          action: EditAction.changeTitle,
          entryId: target.id,
          entryDate: dateStr,
          entryTitle: target.title,
          newValue: quoted.group(1)!,
          explanation: 'Change title to "${quoted.group(1)}"',
        );
      }
    }

    return null;
  }

  EditAction _parseAction(String str) {
    return switch (str.toLowerCase()) {
      'changetitle' => EditAction.changeTitle,
      'changecategory' => EditAction.changeCategory,
      'changemood' => EditAction.changeMood,
      _ => EditAction.append,
    };
  }
}
