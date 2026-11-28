/// Export formats supported by Dear Diary (spec §44).
enum ExportFormat {
  txt,
  markdown,
  json,
  pdf,
}

/// Options configured by the user before running an export operation.
class ExportOptions {
  const ExportOptions({
    required this.format,
    this.dateFrom,
    this.dateTo,
    this.categoryIds,
    this.includeAudioRefs = true,
    this.includePhotoRefs = true,
    this.includeReflections = false,
    this.includePrivateLetters = false,
    this.destinationDirectoryPath,
  });

  final ExportFormat format;

  /// Inclusive start date filter.
  final DateTime? dateFrom;

  /// Inclusive end date filter.
  final DateTime? dateTo;

  /// Specific category IDs to include (null = all categories).
  final Set<String>? categoryIds;

  /// Include "📷 [Photo attached]" references.
  final bool includePhotoRefs;

  /// Include "🎙 [Voice Note]" references.
  final bool includeAudioRefs;

  /// Include daily reflections (quotes, puzzles, Quran).
  final bool includeReflections;

  /// Include private letters (opt-in only — spec §24).
  /// WARNING: private letters are encrypted at rest and highly
  /// personal. Only set this to true with explicit user consent.
  final bool includePrivateLetters;

  /// Custom directory path selected by user to save the export file.
  final String? destinationDirectoryPath;

  /// File extension for this format.
  String get fileExtension => switch (format) {
        ExportFormat.txt => 'txt',
        ExportFormat.markdown => 'md',
        ExportFormat.json => 'json',
        ExportFormat.pdf => 'pdf',
      };

  /// Human-readable format name.
  String get formatName => switch (format) {
        ExportFormat.txt => 'Plain Text',
        ExportFormat.markdown => 'Markdown',
        ExportFormat.json => 'JSON',
        ExportFormat.pdf => 'PDF',
      };
}

/// The result of an export operation.
class ExportResult {
  const ExportResult({
    required this.filePath,
    required this.fileName,
    required this.entryCount,
    required this.fileSizeBytes,
    required this.format,
  });

  /// Full path to the saved file on device.
  final String filePath;

  /// File name only (e.g. "dear_diary_2026-08-24.md").
  final String fileName;

  /// Number of entries exported.
  final int entryCount;

  /// File size in bytes.
  final int fileSizeBytes;

  final ExportFormat format;

  /// Human-readable file size.
  String get fileSizeDisplay {
    if (fileSizeBytes < 1024) return '$fileSizeBytes B';
    if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
