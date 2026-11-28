import 'dart:convert';
import 'dart:io';

import '../../domain/repositories/diary_repository.dart';
import '../gratitude/gratitude_service.dart';
import '../location/footstep_service.dart';

class ImportResult {
  const ImportResult({
    required this.entriesImported,
    this.notesImported = 0,
    this.placesImported = 0,
    this.skippedDuplicates = 0,
    required this.sourceFormat,
  });

  final int entriesImported;
  final int notesImported;
  final int placesImported;
  final int skippedDuplicates;
  final String sourceFormat;

  String get summary {
    final parts = <String>['$entriesImported diary entries'];
    if (notesImported > 0) parts.add('$notesImported jar notes');
    if (placesImported > 0) parts.add('$placesImported map pins');
    if (skippedDuplicates > 0) {
      parts.add('$skippedDuplicates duplicates skipped');
    }
    return 'Imported ${parts.join(', ')} ($sourceFormat).';
  }
}

/// Universal Smart Importer that restores diary entries, gratitude jar notes,
/// and map footsteps from Dear Diary JSON/TXT/Markdown exports, GZip Drive
/// backups, or StoryPad JSON backups.
class ImportService {
  ImportService({required DiaryRepository diaryRepository, this.ownerId = 'local_user'})
      : _diary = diaryRepository;

  final DiaryRepository _diary;
  final String ownerId;

  static const Map<String, int> _monthNames = {
    'january': 1,
    'jan': 1,
    'february': 2,
    'feb': 2,
    'march': 3,
    'mar': 3,
    'april': 4,
    'apr': 4,
    'may': 5,
    'june': 6,
    'jun': 6,
    'july': 7,
    'jul': 7,
    'august': 8,
    'aug': 8,
    'september': 9,
    'sep': 9,
    'sept': 9,
    'october': 10,
    'oct': 10,
    'november': 11,
    'nov': 11,
    'december': 12,
    'dec': 12,
  };

  /// Parses ISO dates (`2026-10-17`) AND human-readable export dates
  /// (`October 17, 2026`, `Oct 17, 2026`, `17 October 2026`).
  static DateTime? parseExportDate(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    final iso = DateTime.tryParse(cleaned);
    if (iso != null) return iso;

    // Match "October 17, 2026" or "Oct 17 2026"
    final mdy = RegExp(r'^([A-Za-z]+)\s+(\d{1,2}),?\s+(\d{4})')
        .firstMatch(cleaned);
    if (mdy != null) {
      final month = _monthNames[mdy.group(1)!.toLowerCase()];
      final day = int.tryParse(mdy.group(2)!);
      final year = int.tryParse(mdy.group(3)!);
      if (month != null && day != null && year != null) {
        return DateTime(year, month, day);
      }
    }

    // Match "17 October 2026"
    final dmy = RegExp(r'^(\d{1,2})\s+([A-Za-z]+),?\s+(\d{4})')
        .firstMatch(cleaned);
    if (dmy != null) {
      final day = int.tryParse(dmy.group(1)!);
      final month = _monthNames[dmy.group(2)!.toLowerCase()];
      final year = int.tryParse(dmy.group(3)!);
      if (month != null && day != null && year != null) {
        return DateTime(year, month, day);
      }
    }
    return null;
  }

  /// Imports data from a selected [file] (`.json`, `.gz`, `.txt`, `.md`).
  Future<ImportResult> importFile(File file) async {
    final bytes = await file.readAsBytes();
    String textContent;

    // 1. Detect GZip header (0x1f, 0x8b)
    if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
      final decompressed = GZipCodec().decode(bytes);
      textContent = utf8.decode(decompressed);
    } else {
      textContent = utf8.decode(bytes);
    }

    final trimmed = textContent.trim();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return importJsonString(trimmed);
    }

    final lowerName = file.path.toLowerCase();
    if (lowerName.endsWith('.md') ||
        trimmed.startsWith('# Dear Diary') ||
        trimmed.contains('\n## ')) {
      return _importMarkdown(trimmed);
    }
    if (!lowerName.endsWith('.txt')) {
      throw const FormatException('Choose a journal JSON, Markdown or text file.');
    }
    return _importPlainText(trimmed);
  }

  /// Imports from a raw JSON string (Dear Diary export, E2EE decrypted payload,
  /// Drive backup, or StoryPad backup).
  Future<ImportResult> importJsonString(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Choose a Dear Diary or StoryPad journal export.');
    }
    final storyTables = decoded['data'] ?? decoded['tables'];
    if (!(decoded['entries'] is List || decoded['stories'] is List ||
        (storyTables is Map && storyTables['stories'] is List) ||
        decoded['gratitudeNotes'] is List || decoded['footsteps'] is List)) {
      throw const FormatException('Unsupported journal. Restore Drive snapshots from Data & Backup.');
    }
    final existing = await _diary.getAll();
    final existingFingerprints = <String>{
      for (final e in existing)
        _fingerprint(e.entryDate, e.title ?? '', e.content),
    };

    int entriesImported = 0;
    int notesImported = 0;
    int placesImported = 0;
    int skipped = 0;
    String format = 'JSON';

    {
      // A. Dear Diary / E2EE / Drive JSON format (`entries`)
      final entriesList = decoded['entries'] as List<dynamic>?;
      if (entriesList != null) {
        for (final raw in entriesList) {
          if (raw is! Map<String, dynamic>) continue;
          final dateStr =
              (raw['entryDate'] ?? raw['date'] ?? raw['createdAt'])?.toString();
          final date =
              (dateStr != null ? parseExportDate(dateStr) : null) ??
                  DateTime.now();
          final title = (raw['title'] as String?)?.trim();
          final content = (raw['content'] as String?) ?? '';
          final categoryId = raw['categoryId'] as String?;
          final moodId = raw['moodId'] as String?;

          final fp = _fingerprint(date, title ?? '', content);
          if (!existingFingerprints.add(fp)) {
            skipped++;
            continue;
          }

          await _diary.create(
            entryDate: date,
            title: title != null && title.isNotEmpty ? title : null,
            categoryId: categoryId,
            moodId: moodId,
            content: content,
          );
          entriesImported++;
        }
      }

      // B. StoryPad Backup format (`tables.stories` or `stories`)
      final tables = storyTables is Map ? storyTables : null;
      final storyPadStories =
          (tables?['stories'] ?? decoded['stories']) as List<dynamic>?;
      if (storyPadStories != null) {
        format = 'StoryPad JSON';
        for (final raw in storyPadStories) {
          if (raw is! Map<String, dynamic>) continue;
          final year = (raw['year'] as num?)?.toInt() ?? DateTime.now().year;
          final month = (raw['month'] as num?)?.toInt() ?? 1;
          final day = (raw['day'] as num?)?.toInt() ?? 1;
          final date = DateTime(year, month, day);

          String title = (raw['title'] as String?) ?? '';
          String body = '';
          final latestContent =
              raw['draft_content'] ?? raw['latest_content'] ?? raw['content'];
          if (latestContent is Map<String, dynamic>) {
            title = (latestContent['title'] as String?) ?? title;
            final pages = latestContent['rich_pages'] ?? latestContent['pages'];
            if (pages is List && pages.isNotEmpty) {
              final pageTexts = <String>[];
              for (final page in pages.whereType<Map>()) {
                final heading = page['title'] as String? ?? '';
                final value = page['markdown'] ?? page['body'] ?? page['memory'];
                final text = value is List
                    ? value.whereType<Map>().map((op) => op['insert']).whereType<String>().join()
                    : value is String ? value : '';
                if (title.isEmpty && pageTexts.isEmpty) title = heading;
                pageTexts.add([if (heading.isNotEmpty && heading != title) heading, text].join('\n'));
              }
              body = pageTexts.join('\n\n');
            }
          } else if (latestContent is String) {
            body = latestContent;
          }

          final fp = _fingerprint(date, title, body);
          if (!existingFingerprints.add(fp)) {
            skipped++;
            continue;
          }
          await _diary.create(
            entryDate: date,
            title: title.trim().isNotEmpty ? title.trim() : null,
            content: body,
          );
          entriesImported++;
        }
      }

      // C. Gratitude Jar Notes (`gratitudeNotes` or `notes`)
      final rawNotes =
          (decoded['gratitudeNotes'] ?? decoded['jarNotes']) as List<dynamic>?;
      if (rawNotes != null) {
        for (final raw in rawNotes) {
          if (raw is! Map<String, dynamic>) continue;
          final text = (raw['note'] ?? raw['text'])?.toString().trim() ?? '';
          if (text.isEmpty) continue;
          final colorCode = (raw['colorCode'] as num?)?.toInt() ?? 0xFFE5A93C;
          await GratitudeService.instance.addNote(
            userId: ownerId,
            text: text,
            colorCode: colorCode,
          );
          notesImported++;
        }
      }

      // D. Visited Places / Footsteps (`footsteps`)
      final rawFootsteps = decoded['footsteps'] as List<dynamic>?;
      if (rawFootsteps != null) {
        for (final raw in rawFootsteps) {
          if (raw is! Map<String, dynamic>) continue;
          try {
            final f = FootstepLocation.fromJson(raw);
            await FootstepService.instance.saveFootstep(f);
            placesImported++;
          } catch (_) {}
        }
      }
    }

    return ImportResult(
      entriesImported: entriesImported,
      notesImported: notesImported,
      placesImported: placesImported,
      skippedDuplicates: skipped,
      sourceFormat: format,
    );
  }

  Future<ImportResult> _importPlainText(String text) async {
    // Strip trailing DAILY REFLECTIONS / PRIVATE LETTERS sections from TXT exports
    var entriesPart = text;
    for (final marker in [
      '           DAILY REFLECTIONS',
      '            PRIVATE LETTERS',
    ]) {
      final idx = entriesPart.indexOf(marker);
      if (idx != -1) {
        entriesPart = entriesPart.substring(0, idx);
      }
    }

    final existing = await _diary.getAll();
    final existingFingerprints = <String>{
      for (final e in existing)
        _fingerprint(e.entryDate, e.title ?? '', e.content),
    };

    int imported = 0;
    int skipped = 0;

    final blocks = entriesPart.split('----------------------------------------');
    for (int i = 0; i < blocks.length; i++) {
      final header = blocks[i].trim();
      if (!header.contains('DATE:')) continue;
      DateTime date = DateTime.now();
      String? title;
      for (final line in header.split('\n')) {
        final t = line.trim();
        if (t.startsWith('DATE:')) {
          final rawDate = t.substring(5).trim();
          date = parseExportDate(rawDate) ?? date;
        } else if (t.startsWith('TITLE:')) {
          title = t.substring(6).trim();
        }
      }
      var body = (i + 1 < blocks.length) ? blocks[i + 1].trim() : '';
      body = body.replaceAll('========================================', '').trim();
      if (body.isEmpty && (title == null || title.isEmpty)) continue;

      final fp = _fingerprint(date, title ?? '', body);
      if (!existingFingerprints.add(fp)) {
        skipped++;
        continue;
      }
      await _diary.create(entryDate: date, title: title, content: body);
      imported++;
    }

    return ImportResult(
      entriesImported: imported,
      skippedDuplicates: skipped,
      sourceFormat: 'Plain Text',
    );
  }

  Future<ImportResult> _importMarkdown(String md) async {
    // Strip trailing `# Daily Reflections` and `# Private Letters` sections
    // so reflection items (`### 2026-10-20 — puzzle`) are never merged into entries!
    var entriesOnlyMd = md;
    for (final sectionHeader in [
      '\n# Daily Reflections',
      '\n# Private Letters',
    ]) {
      final idx = entriesOnlyMd.indexOf(sectionHeader);
      if (idx != -1) {
        entriesOnlyMd = entriesOnlyMd.substring(0, idx);
      }
    }

    final existing = await _diary.getAll();
    final existingFingerprints = <String>{
      for (final e in existing)
        _fingerprint(e.entryDate, e.title ?? '', e.content),
    };

    int imported = 0;
    int skipped = 0;

    final sections = entriesOnlyMd.split('\n## ');
    for (int i = 1; i < sections.length; i++) {
      final lines = sections[i].split('\n');
      final heading = lines.first.trim();
      String? title;
      DateTime date = DateTime.now();
      if (heading.contains('—')) {
        final parts = heading.split('—');
        date = parseExportDate(parts.first.trim()) ?? date;
        title = parts.sublist(1).join('—').trim();
      } else {
        date = parseExportDate(heading) ?? date;
      }

      final bodyLines = <String>[];
      for (final line in lines.skip(1)) {
        final trimmedLine = line.trim();
        if (trimmedLine.startsWith('*Word count:') || trimmedLine == '---') {
          continue;
        }
        // Stop if a reflection subheading appears
        if (RegExp(r'^###\s+\d{4}-\d{2}-\d{2}\s*—').hasMatch(trimmedLine)) {
          break;
        }
        bodyLines.add(line);
      }
      final body = bodyLines.join('\n').trim();
      if (body.isEmpty && (title == null || title.isEmpty)) continue;

      final fp = _fingerprint(date, title ?? '', body);
      if (!existingFingerprints.add(fp)) {
        skipped++;
        continue;
      }
      await _diary.create(entryDate: date, title: title, content: body);
      imported++;
    }

    return ImportResult(
      entriesImported: imported,
      skippedDuplicates: skipped,
      sourceFormat: 'Markdown',
    );
  }

  String _fingerprint(DateTime date, String title, String content) {
    final d = '${date.year}-${date.month}-${date.day}';
    return jsonEncode([d, title.trim(), content.trim()]);
  }
}
