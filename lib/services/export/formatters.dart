import 'dart:convert';

import '../../core/utils/date_format.dart';
import '../../core/utils/date_iso.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/export_options.dart';

/// Aggregated container of all data to format for export.
class ExportData {
  const ExportData({
    required this.entries,
    this.reflections = const [],
    this.privateLetters = const [],
    required this.exportedAt,
  });

  final List<DiaryEntry> entries;
  final List<Map<String, dynamic>> reflections;
  final List<Map<String, dynamic>> privateLetters;
  final DateTime exportedAt;
}

/// Plain text formatter (spec §44).
abstract final class TxtFormatter {
  static String format(ExportData data, ExportOptions options) {
    final buffer = StringBuffer();
    buffer.writeln('========================================');
    buffer.writeln('           DEAR DIARY EXPORT            ');
    buffer.writeln('========================================');
    buffer.writeln('Exported on: ${DiaryDateFormat.longDate(data.exportedAt)}');
    buffer.writeln('Total entries: ${data.entries.length}');
    buffer.writeln('========================================\n');

    for (final entry in data.entries) {
      final date = DiaryDateFormat.longDate(entry.entryDate);
      final title = (entry.title ?? '').trim();

      buffer.writeln('----------------------------------------');
      buffer.writeln('DATE: $date');
      if (title.isNotEmpty) {
        buffer.writeln('TITLE: $title');
      }
      buffer.writeln('WORDS: ${entry.wordCount}');
      buffer.writeln('----------------------------------------\n');
      buffer.writeln(entry.content.trim());
      buffer.writeln('\n');
    }

    if (data.reflections.isNotEmpty && options.includeReflections) {
      buffer.writeln('========================================');
      buffer.writeln('           DAILY REFLECTIONS            ');
      buffer.writeln('========================================\n');
      for (final ref in data.reflections) {
        buffer.writeln('DATE: ${ref["date"] ?? ""} | TYPE: ${ref["type"] ?? ""}');
        if (ref['response'] != null) {
          buffer.writeln('${ref["response"]}\n');
        }
      }
    }

    if (data.privateLetters.isNotEmpty && options.includePrivateLetters) {
      buffer.writeln('========================================');
      buffer.writeln('            PRIVATE LETTERS             ');
      buffer.writeln('========================================\n');
      for (final letter in data.privateLetters) {
        buffer.writeln('DATE: ${letter["date"] ?? ""} | TITLE: ${letter["title"] ?? ""}');
        if (letter['content'] != null) {
          buffer.writeln('${letter["content"]}\n');
        }
      }
    }

    return buffer.toString();
  }
}

/// Markdown formatter (spec §44).
abstract final class MarkdownFormatter {
  static String format(ExportData data, ExportOptions options) {
    final buffer = StringBuffer();
    buffer.writeln('# Dear Diary Export');
    buffer.writeln('');
    buffer.writeln('- **Exported at:** ${DiaryDateFormat.longDate(data.exportedAt)}');
    buffer.writeln('- **Total Entries:** ${data.entries.length}');
    buffer.writeln('');
    buffer.writeln('---');
    buffer.writeln('');

    for (final entry in data.entries) {
      final date = DiaryDateFormat.longDate(entry.entryDate);
      final title = (entry.title ?? '').trim();

      if (title.isNotEmpty) {
        buffer.writeln('## $date — $title');
      } else {
        buffer.writeln('## $date');
      }
      buffer.writeln('');
      buffer.writeln('*Word count: ${entry.wordCount}*');
      buffer.writeln('');
      buffer.writeln(entry.content.trim());
      buffer.writeln('');
      buffer.writeln('---');
      buffer.writeln('');
    }

    if (data.reflections.isNotEmpty && options.includeReflections) {
      buffer.writeln('# Daily Reflections');
      buffer.writeln('');
      for (final reflection in data.reflections) {
        buffer.writeln(
            '### ${reflection["date"] ?? ""} — ${reflection["type"] ?? ""}');
        buffer.writeln('');
        if (reflection['response'] != null) {
          buffer.writeln(reflection['response']);
          buffer.writeln('');
        }
      }
    }

    if (data.privateLetters.isNotEmpty && options.includePrivateLetters) {
      buffer.writeln('# Private Letters');
      buffer.writeln('');
      for (final letter in data.privateLetters) {
        buffer.writeln('### ${letter["date"] ?? ""} — ${letter["title"] ?? ""}');
        buffer.writeln('');
        if (letter['content'] != null) {
          buffer.writeln(letter['content']);
          buffer.writeln('');
        }
      }
    }

    return buffer.toString();
  }
}

/// JSON formatter (spec §44: machine-readable).
abstract final class JsonFormatter {
  static String format(ExportData data, ExportOptions options) {
    final json = <String, dynamic>{
      'metadata': {
        'app': 'Dear Diary',
        'exportedAt': data.exportedAt.toIso8601String(),
        'format': 'json',
        'entryCount': data.entries.length,
      },
      'entries': [
        for (final entry in data.entries)
          {
            'id': entry.id,
            'date': DateIso.format(entry.entryDate),
            'title': (entry.title ?? '').trim(),
            'categoryId': entry.categoryId,
            'moodId': entry.moodId,
            'content': entry.content,
            'wordCount': entry.wordCount,
            'createdAt': entry.createdAt.toIso8601String(),
          }
      ],
      if (data.reflections.isNotEmpty && options.includeReflections)
        'reflections': data.reflections,
      if (data.privateLetters.isNotEmpty && options.includePrivateLetters)
        'privateLetters': data.privateLetters,
    };

    return const JsonEncoder.withIndent('  ').convert(json);
  }
}
