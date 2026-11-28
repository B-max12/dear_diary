import 'dart:convert';

import '../../core/utils/date_iso.dart';
import '../../domain/entities/diary_analysis.dart';
import '../local/database/app_database.dart' as local;

abstract final class AnalysisMappers {
  static DiaryAnalysis summaryToDomain(local.AiSummary row) {
    final metadata = _decodeMetadata(row.metadata);

    return DiaryAnalysis(
      id: row.id,
      userId: row.userId,
      type: row.summaryType,
      periodStart: DateIso.parse(row.periodStart),
      periodEnd: DateIso.parse(row.periodEnd),
      summary: row.content,
      importantMemories: _list(metadata['importantMemories']),
      recurringTopics: _list(metadata['recurringTopics']),
      goalsMentioned: _list(metadata['goalsMentioned']),
      writingPatterns: _str(metadata['writingPatterns']),
      moodObservations: _str(metadata['moodObservations']),
      highlights: _list(metadata['highlights']),
      unfinishedThoughts: _list(metadata['unfinishedThoughts']),
      questionsToThinkAbout: _list(metadata['questionsToThinkAbout']),
      provider: row.provider,
      model: row.model,
      sourceUpdatedAt: row.sourceUpdatedAt,
      createdAt: row.createdAt,
    );
  }

  static Map<String, dynamic> summaryCloudJson(local.AiSummary row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'summary_type': row.summaryType,
        'period_start': row.periodStart,
        'period_end': row.periodEnd,
        'content': row.content,
        'provider': row.provider,
        'model': row.model,
        'source_updated_at': row.sourceUpdatedAt?.toUtc().toIso8601String(),
        'metadata': _decodeMetadata(row.metadata),
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };

  static Map<String, dynamic> insightCloudJson(local.AiInsight row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'topic': row.topic,
        'frequency': row.frequency,
        'period': row.period,
        'confidence': row.confidence,
        'metadata': _decodeMetadata(row.metadata),
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };

  static Map<String, dynamic> _decodeMetadata(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  static String _str(dynamic v) => v is String ? v : '';

  static List<String> _list(dynamic v) {
    if (v is! List) return const [];
    return v.whereType<String>().toList();
  }
}
