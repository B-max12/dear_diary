import '../../../domain/entities/chat_message.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/diary_search_query.dart';
import '../../../domain/repositories/analysis_repository.dart';
import '../../../domain/repositories/diary_repository.dart';
import '../search/embedding_service.dart';

/// Result returned by executing a [ChatTool].
class ToolResult {
  const ToolResult({
    required this.outputText,
    this.entryRefs = const [],
    this.rawData,
  });

  final String outputText;
  final List<EntryReference> entryRefs;
  final Map<String, dynamic>? rawData;
}

/// Abstract contract for internal tools invoked by the chatbot.
abstract class ChatTool {
  String get name;
  String get description;
  Future<ToolResult> execute(Map<String, dynamic> params);
}

/// Tool for searching diary entries by keyword query.
class SearchEntriesTool extends ChatTool {
  SearchEntriesTool(this._repo);

  final DiaryRepository _repo;

  @override
  String get name => 'search_entries';

  @override
  String get description => 'Searches diary entries using keyword queries.';

  @override
  Future<ToolResult> execute(Map<String, dynamic> params) async {
    final query = params['query']?.toString() ?? '';
    if (query.trim().isEmpty) {
      return const ToolResult(outputText: 'No search term provided.');
    }

    final entries = await _repo.search(DiarySearchQuery(term: query));
    if (entries.isEmpty) {
      return ToolResult(outputText: 'No entries found matching "$query".');
    }

    final buffer = StringBuffer('Found ${entries.length} matching entries:\n\n');
    final refs = <EntryReference>[];

    for (final e in entries.take(5)) {
      final dateStr = e.entryDate.toIso8601String().substring(0, 10);
      refs.add(EntryReference(entryId: e.id, date: dateStr, title: e.title));
      buffer.writeln('- [$dateStr] "${e.title ?? 'Untitled'}":');
      buffer.writeln('  ${_truncate(e.content, 200)}');
    }

    return ToolResult(outputText: buffer.toString(), entryRefs: refs);
  }

  String _truncate(String text, int maxLen) {
    final t = text.trim();
    if (t.length <= maxLen) return t;
    return '${t.substring(0, maxLen)}...';
  }
}

/// Tool for finding semantically relevant entries using vector similarity.
class SemanticSearchTool extends ChatTool {
  SemanticSearchTool(this._embeddingService, this._diaryRepo);

  final EmbeddingService _embeddingService;
  final DiaryRepository _diaryRepo;

  @override
  String get name => 'semantic_search';

  @override
  String get description => 'Finds memories and diary entries by semantic meaning.';

  @override
  Future<ToolResult> execute(Map<String, dynamic> params) async {
    final query = params['query']?.toString() ?? '';
    if (query.trim().isEmpty || !_embeddingService.isReady) {
      return const ToolResult(outputText: 'Semantic search is currently unavailable or empty query.');
    }

    final results = await _embeddingService.semanticSearch(query, limit: 5);
    if (results.isEmpty) {
      return ToolResult(outputText: 'No semantically matching entries found for "$query".');
    }

    final buffer = StringBuffer('Semantically relevant entries:\n\n');
    final refs = <EntryReference>[];

    for (final res in results) {
      final entry = await _diaryRepo.getById(res.entryId);
      if (entry != null) {
        final dateStr = entry.entryDate.toIso8601String().substring(0, 10);
        refs.add(EntryReference(entryId: entry.id, date: dateStr, title: entry.title));
        buffer.writeln('- [$dateStr] "${entry.title ?? 'Untitled'}" (relevance: ${(res.score * 100).round()}%):');
        buffer.writeln('  ${res.matchedChunk}');
      }
    }

    return ToolResult(outputText: buffer.toString(), entryRefs: refs);
  }
}

/// Tool for retrieving a specific entry by date or ID.
class GetEntryTool extends ChatTool {
  GetEntryTool(this._repo);

  final DiaryRepository _repo;

  @override
  String get name => 'get_entry';

  @override
  String get description => 'Retrieves full details of an entry by ID or date.';

  @override
  Future<ToolResult> execute(Map<String, dynamic> params) async {
    final entryId = params['entryId']?.toString();
    final dateStr = params['date']?.toString();

    DiaryEntry? entry;
    if (entryId != null && entryId.isNotEmpty) {
      entry = await _repo.getById(entryId);
    } else if (dateStr != null) {
      final parsedDate = DateTime.tryParse(dateStr);
      if (parsedDate != null) {
        final entries = await _repo.getByDate(parsedDate);
        entry = entries.firstOrNull;
      }
    }

    if (entry == null) {
      return const ToolResult(outputText: 'Entry not found.');
    }

    final date = entry.entryDate.toIso8601String().substring(0, 10);
    final ref = EntryReference(entryId: entry.id, date: date, title: entry.title);

    final text = 'Entry [$date] "${entry.title ?? 'Untitled'}":\n\n${entry.content}';
    return ToolResult(outputText: text, entryRefs: [ref]);
  }
}

/// Tool for retrieving summary statistics about user entries.
class GetStatisticsTool extends ChatTool {
  GetStatisticsTool(this._repo);

  final DiaryRepository _repo;

  @override
  String get name => 'get_statistics';

  @override
  String get description => 'Computes high-level statistics about total entries and word count.';

  @override
  Future<ToolResult> execute(Map<String, dynamic> params) async {
    final entries = await _repo.getAll();
    if (entries.isEmpty) {
      return const ToolResult(outputText: 'No diary entries recorded yet.');
    }

    int totalWords = 0;
    for (final e in entries) {
      totalWords += e.wordCount;
    }

    final avgWords = (totalWords / entries.length).round();
    final text = '''
Diary Statistics:
- Total Entries: ${entries.length}
- Total Words Written: $totalWords
- Average Words per Entry: $avgWords
''';

    return ToolResult(
      outputText: text,
      rawData: {
        'totalEntries': entries.length,
        'totalWords': totalWords,
        'averageWords': avgWords,
      },
    );
  }
}

/// Tool for retrieving periodic analysis summaries.
class GetSummaryTool extends ChatTool {
  GetSummaryTool(this._analysisRepo);

  final AnalysisRepository _analysisRepo;

  @override
  String get name => 'get_summary';

  @override
  String get description => 'Retrieves recent AI analysis summary if available.';

  @override
  Future<ToolResult> execute(Map<String, dynamic> params) async {
    final stream = _analysisRepo.watchAll();
    final analyses = await stream.first;
    if (analyses.isEmpty) {
      return const ToolResult(outputText: 'No periodic summaries have been generated yet.');
    }

    final latest = analyses.first;
    final text = '''
Summary (${latest.type}): ${latest.summary}

Key highlights:
${latest.highlights.map((h) => '- $h').join('\n')}

Recurring topics:
${latest.recurringTopics.map((t) => '- $t').join('\n')}
''';

    return ToolResult(outputText: text, rawData: latest.toMetadataJson());
  }
}
