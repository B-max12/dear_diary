import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/utils/date_iso.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/export_options.dart';
import '../../domain/repositories/diary_repository.dart';
import '../../domain/repositories/private_letter_repository.dart';
import '../../domain/repositories/reflection_repository.dart';
import 'formatters.dart';
import 'pdf_formatter.dart';

/// Service that coordinates diary export operations (spec §84, §44).
/// Completely offline, privacy-safe, with opt-in for private letters.
class ExportService {
  ExportService({
    required DiaryRepository diaryRepository,
    required ReflectionRepository reflectionRepository,
    required PrivateLetterRepository letterRepository,
  })  : _diary = diaryRepository,
        _reflections = reflectionRepository,
        _letters = letterRepository;

  final DiaryRepository _diary;
  final ReflectionRepository _reflections;
  final PrivateLetterRepository _letters;

  /// Runs the export based on the given [options] and saves the file locally.
  Future<ExportResult> export(ExportOptions options) async {
    // 1. Filter entries
    final entries = await _filterEntries(options);

    // 2. Gather optional reflections
    final reflections = options.includeReflections
        ? await _getReflections()
        : const <Map<String, dynamic>>[];

    // 3. Gather optional private letters (OPT-IN ONLY — spec §24)
    final letters = options.includePrivateLetters
        ? await _getPrivateLetters()
        : const <Map<String, dynamic>>[];

    final data = ExportData(
      entries: entries,
      reflections: reflections,
      privateLetters: letters,
      exportedAt: DateTime.now(),
    );

    // 4. Output directory & filename
    Directory directory;
    if (options.destinationDirectoryPath != null &&
        options.destinationDirectoryPath!.trim().isNotEmpty &&
        Directory(options.destinationDirectoryPath!).existsSync()) {
      directory = Directory(options.destinationDirectoryPath!);
    } else {
      Directory? defaultDir;
      try {
        defaultDir = await getDownloadsDirectory();
      } catch (_) {}
      directory = defaultDir ?? await getApplicationDocumentsDirectory();
    }
    final dateTag = DateIso.format(DateTime.now());
    final fileName = 'dear_diary_$dateTag.${options.fileExtension}';
    final file = File('${directory.path}/$fileName');

    // 5. Generate content & write file
    switch (options.format) {
      case ExportFormat.txt:
        final content = TxtFormatter.format(data, options);
        await file.writeAsString(content);
        break;

      case ExportFormat.markdown:
        final content = MarkdownFormatter.format(data, options);
        await file.writeAsString(content);
        break;

      case ExportFormat.json:
        final content = JsonFormatter.format(data, options);
        await file.writeAsString(content);
        break;

      case ExportFormat.pdf:
        final bytes = await PdfFormatter.format(data, options);
        await file.writeAsBytes(bytes);
        break;
    }

    final fileSize = await file.length();

    return ExportResult(
      filePath: file.path,
      fileName: fileName,
      entryCount: entries.length,
      fileSizeBytes: fileSize,
      format: options.format,
    );
  }

  Future<List<DiaryEntry>> _filterEntries(ExportOptions options) async {
    List<DiaryEntry> entries;

    if (options.dateFrom != null && options.dateTo != null) {
      entries = await _diary.getBetweenDates(
        options.dateFrom!,
        options.dateTo!,
      );
    } else if (options.dateFrom != null) {
      entries = await _diary.getBetweenDates(
        options.dateFrom!,
        DateTime.now(),
      );
    } else if (options.dateTo != null) {
      entries = await _diary.getBetweenDates(
        DateTime(2000, 1, 1),
        options.dateTo!,
      );
    } else {
      entries = await _diary.getAll();
    }

    // Filter by categories (if selected)
    if (options.categoryIds != null && options.categoryIds!.isNotEmpty) {
      return entries
          .where((e) =>
              e.categoryId != null &&
              options.categoryIds!.contains(e.categoryId))
          .toList();
    }

    return entries;
  }

  Future<List<Map<String, dynamic>>> _getReflections() async {
    try {
      final history = await _reflections.watchHistory().first;
      return [
        for (final item in history)
          {
            'date': DateIso.format(item.date),
            'type': item.type,
            'response': item.response,
          }
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> _getPrivateLetters() async {
    try {
      final letters = await _letters.getAll();
      return [
        for (final letter in letters)
          {
            'date': DateIso.format(letter.date),
            'title': letter.title ?? '',
            'content': letter.content, // Decrypted for export
          }
      ];
    } catch (_) {
      return const [];
    }
  }
}
