import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../../../domain/entities/export_options.dart';
import '../../../services/export/import_service.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/export_providers.dart';

/// Screen for exporting diary entries into various formats (spec §84, §44).
class ExportScreen extends ConsumerWidget {
  const ExportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selectedFormat = ref.watch(exportFormatProvider);
    final dateFrom = ref.watch(exportDateFromProvider);
    final dateTo = ref.watch(exportDateToProvider);
    final selectedCategoryIds = ref.watch(exportCategoryIdsProvider);
    final includeReflections = ref.watch(exportIncludeReflectionsProvider);
    final includePrivateLetters = ref.watch(exportIncludePrivateLettersProvider);
    final isGenerating = ref.watch(exportIsGeneratingProvider);
    final result = ref.watch(exportResultProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final destDir = ref.watch(exportDestinationDirectoryProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Export & Import Diary'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Smart Import & Migration Section ─────────────────────
            Text(
              'Import & Recover Entries',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Import from a Dear Diary export (.json, .txt, .md), or a StoryPad JSON export. Text and Markdown are preserved across pages.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _importFromFile(context, ref),
                    icon: const Icon(Icons.file_upload_outlined, size: 18),
                    label: const Text('Import File'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),

            // ── Format Selector ───────────────────────────────────────
            Text('Export Format', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final format in ExportFormat.values)
                  ChoiceChip(
                    label: Text(_formatLabel(format)),
                    selected: selectedFormat == format,
                    onSelected: (selected) {
                      if (selected) {
                        ref.read(exportFormatProvider.notifier).state = format;
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 20),

            // ── Date Range ───────────────────────────────────────────
            Text('Date Range', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(
                      dateFrom == null
                          ? 'From: All time'
                          : 'From: ${DiaryDateFormat.shortDate(dateFrom)}',
                    ),
                    onPressed: () => _pickDate(context, ref, isFrom: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(
                      dateTo == null
                          ? 'To: Now'
                          : 'To: ${DiaryDateFormat.shortDate(dateTo)}',
                    ),
                    onPressed: () => _pickDate(context, ref, isFrom: false),
                  ),
                ),
              ],
            ),
            if (dateFrom != null || dateTo != null) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    ref.read(exportDateFromProvider.notifier).state = null;
                    ref.read(exportDateToProvider.notifier).state = null;
                  },
                  child: const Text('Clear date range'),
                ),
              ),
            ],
            const SizedBox(height: 16),

            // ── Categories ───────────────────────────────────────────
            Text('Categories', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            categoriesAsync.when(
              data: (categories) {
                final isAll = selectedCategoryIds == null ||
                    selectedCategoryIds.isEmpty;
                return Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: isAll,
                      onSelected: (_) {
                        ref.read(exportCategoryIdsProvider.notifier).state = null;
                      },
                    ),
                    for (final cat in categories)
                      FilterChip(
                        label: Text(cat.name),
                        selected: selectedCategoryIds?.contains(cat.id) ?? false,
                        onSelected: (selected) {
                          final current =
                              Set<String>.from(selectedCategoryIds ?? {});
                          if (selected) {
                            current.add(cat.id);
                          } else {
                            current.remove(cat.id);
                          }
                          ref.read(exportCategoryIdsProvider.notifier).state =
                              current.isEmpty ? null : current;
                        },
                      ),
                  ],
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 20),

            // ── Include sections ─────────────────────────────────────
            Text('Additional Content', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include Daily Reflections'),
              subtitle: const Text('Quotes, puzzles, and reflections'),
              value: includeReflections,
              onChanged: (val) {
                ref.read(exportIncludeReflectionsProvider.notifier).state = val;
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include Private Letters'),
              subtitle: const Text(
                'Decrypted in export: only include if you intend to share/save them outside the vault.',
              ),
              value: includePrivateLetters,
              onChanged: (val) async {
                if (val) {
                  final confirmed = await _confirmPrivateLetters(context);
                  if (confirmed == true) {
                    ref.read(exportIncludePrivateLettersProvider.notifier).state =
                        true;
                  }
                } else {
                  ref.read(exportIncludePrivateLettersProvider.notifier).state =
                      false;
                }
              },
            ),
            const SizedBox(height: 20),

            // ── Save Location (Req 8) ─────────────────────────────────
            Text('Save Location', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.folder_outlined, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            destDir ?? 'Default Documents Folder',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontFamily: destDir != null ? 'monospace' : null,
                              fontSize: destDir != null ? 12 : 14,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            destDir == null
                                ? 'App will save in device default Documents / Downloads'
                                : 'Custom directory selected',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.drive_file_move_outlined, size: 16),
                      label: Text(destDir == null ? 'Choose Folder' : 'Change'),
                      onPressed: () async {
                        final chosen = await AppLockService.runWithPickerBypass(
                          () => FilePicker.getDirectoryPath(),
                        );
                        if (chosen != null && chosen.isNotEmpty) {
                          ref.read(exportDestinationDirectoryProvider.notifier).state = chosen;
                        }
                      },
                    ),
                    if (destDir != null) ...[
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: 'Reset to default folder',
                        onPressed: () {
                          ref.read(exportDestinationDirectoryProvider.notifier).state = null;
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ── Export Action Button ─────────────────────────────────
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: isGenerating ? null : () => runExport(ref),
                icon: isGenerating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.file_download_outlined),
                label: Text(
                  isGenerating ? 'Generating Export...' : 'Export Diary',
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ── Result Card ──────────────────────────────────────────
            if (result != null) _ResultCard(result: result, theme: theme),
          ],
        ),
      ),
    );
  }

  String _formatLabel(ExportFormat format) => switch (format) {
        ExportFormat.txt => 'Plain Text (.txt)',
        ExportFormat.markdown => 'Markdown (.md)',
        ExportFormat.json => 'JSON (.json)',
        ExportFormat.pdf => 'PDF Document (.pdf)',
      };

  Future<void> _pickDate(BuildContext context, WidgetRef ref,
      {required bool isFrom}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (picked != null) {
      if (isFrom) {
        ref.read(exportDateFromProvider.notifier).state = picked;
      } else {
        ref.read(exportDateToProvider.notifier).state = picked;
      }
    }
  }

  Future<void> _importFromFile(BuildContext context, WidgetRef ref) async {
    final picked = await AppLockService.runWithPickerBypass(
      () => FilePicker.pickFiles(
        type: FileType.any,
        dialogTitle: 'Select Diary Backup / Export File',
      ),
    );

    final filePath = picked.firstOrNull?.path;
    if (filePath == null || !context.mounted) return;

    try {
      final importer = ImportService(
        diaryRepository: ref.read(diaryRepositoryProvider),
        ownerId: ref.read(sessionReaderProvider).currentUserId!,
      );
      final res = await importer.importFile(File(filePath));
      ref.invalidate(allEntriesProvider);
      ref.invalidate(todayEntriesProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ ${res.summary}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  Future<bool?> _confirmPrivateLetters(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Include Private Letters?'),
        content: const Text(
          'Private letters are normally encrypted in your private vault. '
          'Including them in the export will write them as readable plaintext '
          'in the output file. Anyone who opens the exported file will be able to read them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('I Understand, Include Them'),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.theme});

  final ExportResult result;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.primary.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_outline,
                    size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Export Complete',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('File: ${result.fileName}', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text(
              'Entries: ${result.entryCount} · Size: ${result.fileSizeDisplay}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Text('Saved locally to:', style: theme.textTheme.labelSmall),
            const SizedBox(height: 2),
            SelectableText(
              result.filePath,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
