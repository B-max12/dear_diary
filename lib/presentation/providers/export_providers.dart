import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/export_options.dart';
import '../../services/export/export_service.dart';
import 'diary_providers.dart';
import 'letter_providers.dart';
import 'reflection_providers.dart';

/// The export service provider.
final Provider<ExportService> exportServiceProvider =
    Provider<ExportService>((ref) {
  return ExportService(
    diaryRepository: ref.watch(diaryRepositoryProvider),
    reflectionRepository: ref.watch(reflectionRepositoryProvider),
    letterRepository: ref.watch(privateLetterRepositoryProvider),
  );
});

/// Selected format.
final exportFormatProvider =
    NotifierProvider<ExportFormatController, ExportFormat>(
        ExportFormatController.new);

class ExportFormatController extends Notifier<ExportFormat> {
  @override
  ExportFormat build() => ExportFormat.markdown;

  @override
  set state(ExportFormat value) => super.state = value;
}

/// Export date range (null = all time).
final exportDateFromProvider =
    NotifierProvider<ExportDateFromController, DateTime?>(
        ExportDateFromController.new);

class ExportDateFromController extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  @override
  set state(DateTime? value) => super.state = value;
}

final exportDateToProvider =
    NotifierProvider<ExportDateToController, DateTime?>(
        ExportDateToController.new);

class ExportDateToController extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  @override
  set state(DateTime? value) => super.state = value;
}

/// Selected category IDs (null = all).
final exportCategoryIdsProvider =
    NotifierProvider<ExportCategoryIdsController, Set<String>?>(
        ExportCategoryIdsController.new);

class ExportCategoryIdsController extends Notifier<Set<String>?> {
  @override
  Set<String>? build() => null;

  @override
  set state(Set<String>? value) => super.state = value;
}

/// Include flags.
final exportIncludeReflectionsProvider =
    NotifierProvider<ExportIncludeReflectionsController, bool>(
        ExportIncludeReflectionsController.new);

class ExportIncludeReflectionsController extends Notifier<bool> {
  @override
  bool build() => false;

  @override
  set state(bool value) => super.state = value;
}

final exportIncludePrivateLettersProvider =
    NotifierProvider<ExportIncludePrivateLettersController, bool>(
        ExportIncludePrivateLettersController.new);

class ExportIncludePrivateLettersController extends Notifier<bool> {
  @override
  bool build() => false;

  @override
  set state(bool value) => super.state = value;
}

/// Custom export destination directory (null = default platform documents/downloads).
final exportDestinationDirectoryProvider =
    NotifierProvider<ExportDestinationDirectoryController, String?>(
        ExportDestinationDirectoryController.new);

class ExportDestinationDirectoryController extends Notifier<String?> {
  @override
  String? build() => null;

  @override
  set state(String? value) => super.state = value;
}

/// The result of the last export.
final exportResultProvider =
    NotifierProvider<ExportResultController, ExportResult?>(
        ExportResultController.new);

class ExportResultController extends Notifier<ExportResult?> {
  @override
  ExportResult? build() => null;

  @override
  set state(ExportResult? value) => super.state = value;
}

/// Whether an export is currently generating.
final exportIsGeneratingProvider =
    NotifierProvider<ExportIsGeneratingController, bool>(
        ExportIsGeneratingController.new);

class ExportIsGeneratingController extends Notifier<bool> {
  @override
  bool build() => false;

  @override
  set state(bool value) => super.state = value;
}

/// Builds the ExportOptions from current UI state.
ExportOptions buildExportOptions(WidgetRef ref) {
  return ExportOptions(
    format: ref.read(exportFormatProvider),
    dateFrom: ref.read(exportDateFromProvider),
    dateTo: ref.read(exportDateToProvider),
    categoryIds: ref.read(exportCategoryIdsProvider),
    includeReflections: ref.read(exportIncludeReflectionsProvider),
    includePrivateLetters: ref.read(exportIncludePrivateLettersProvider),
    destinationDirectoryPath: ref.read(exportDestinationDirectoryProvider),
  );
}

/// Triggers the export and updates the result state.
Future<void> runExport(WidgetRef ref) async {
  final service = ref.read(exportServiceProvider);
  final options = buildExportOptions(ref);

  ref.read(exportIsGeneratingProvider.notifier).state = true;
  ref.read(exportResultProvider.notifier).state = null;

  try {
    final result = await service.export(options);
    ref.read(exportResultProvider.notifier).state = result;
  } catch (_) {
    ref.read(exportResultProvider.notifier).state = null;
  } finally {
    ref.read(exportIsGeneratingProvider.notifier).state = false;
  }
}
