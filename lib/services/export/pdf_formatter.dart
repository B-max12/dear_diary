import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/date_format.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/export_options.dart';
import 'formatters.dart';

/// PDF formatter for Dear Diary exports (spec §44).
abstract final class PdfFormatter {
  static Future<Uint8List> format(ExportData data, ExportOptions options) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        header: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(bottom: 12),
            child: pw.Text(
              'Dear Diary — Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          );
        },
        build: (pw.Context context) => [
          // ── Header / Cover ──────────────────────────────────────────
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Dear Diary',
                  style: pw.TextStyle(
                    fontSize: 26,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.brown900,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Exported on ${DiaryDateFormat.longDate(data.exportedAt)} · ${data.entries.length} Entries',
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                ),
                pw.SizedBox(height: 16),
                pw.Divider(color: PdfColors.brown400, thickness: 1),
                pw.SizedBox(height: 20),
              ],
            ),
          ),

          // ── Entries ─────────────────────────────────────────────────
          for (final entry in data.entries) ..._buildEntry(entry, options),
        ],
      ),
    );

    return pdf.save();
  }

  static List<pw.Widget> _buildEntry(
      DiaryEntry entry, ExportOptions options) {
    final title = (entry.title ?? '').trim();

    return [
      pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 20),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Date + title.
            pw.Text(
              '${DiaryDateFormat.longDate(entry.entryDate)}${title.isNotEmpty ? ' — $title' : ''}',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.brown800,
              ),
            ),
            pw.SizedBox(height: 3),

            // Metadata line.
            pw.Text(
              '${entry.wordCount} words',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
            pw.SizedBox(height: 8),

            // Content.
            pw.Text(
              entry.content.trim(),
              style: const pw.TextStyle(
                fontSize: 10,
                lineSpacing: 3,
                color: PdfColors.black,
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Divider(color: PdfColors.brown200, thickness: 0.5),
            pw.SizedBox(height: 10),
          ],
        ),
      ),
    ];
  }
}
