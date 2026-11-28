import 'dart:convert';

import '../../domain/entities/entry_block.dart';
import 'app_uuid.dart';

/// Converts between flutter_quill Delta-JSON and [EntryBlock] rows.
///
/// This codec is 100% flutter_quill-FREE — it operates on plain JSON
/// (`List<Map<String, dynamic>>` ops). All quill API usage stays in
/// `rich_editor_field.dart` and `rich_text_toolbar.dart`.
abstract final class BlockCodec {
  // ── Delta JSON → domain blocks ──────────────────────────────

  /// Converts a Quill Delta ops list into domain [EntryBlock] rows.
  ///
  /// Each logical block (text paragraph, heading, quote, divider)
  /// becomes one [EntryBlock] with the full Delta ops slice stored
  /// as JSON in `content` for round-trip fidelity.
  static List<EntryBlock> fromDeltaJson({
    required String entryId,
    required String userId,
    required List<dynamic> deltaOps,
  }) {
    final blocks = <EntryBlock>[];
    var position = 0;

    // Walk ops and accumulate text segments per logical line/block.
    final currentOps = <Map<String, dynamic>>[];
    String? pendingBlockType;
    Map<String, dynamic> pendingMeta = {};

    for (final raw in deltaOps) {
      if (raw is! Map) continue;
      final op = Map<String, dynamic>.from(raw);
      final insert = op['insert'];

      // Embed object (e.g. divider).
      if (insert is Map) {
        // Flush any accumulated text ops first.
        if (currentOps.isNotEmpty) {
          blocks.add(_makeBlock(
            entryId: entryId,
            userId: userId,
            position: position++,
            blockType: pendingBlockType ?? 'text',
            metadata: pendingMeta,
            ops: currentOps,
          ));
          currentOps.clear();
          pendingBlockType = null;
          pendingMeta = {};
        }

        if (insert.containsKey('divider')) {
          blocks.add(EntryBlock(
            id: AppUuid.generate(),
            userId: userId,
            entryId: entryId,
            blockType: 'divider',
            position: position++,
            content: jsonEncode([op]),
            metadata: const <String, dynamic>{},
          ));
        } else {
          // Future embeds (image/audio) — store as-is.
          blocks.add(EntryBlock(
            id: AppUuid.generate(),
            userId: userId,
            entryId: entryId,
            blockType: insert.keys.first,
            position: position++,
            content: jsonEncode([op]),
            metadata: Map<String, dynamic>.from(insert),
          ));
        }
        continue;
      }

      // Text insert — may contain multiple newlines.
      if (insert is! String) continue;

      final attrs = op['attributes'] as Map<String, dynamic>?;

      // Split on newlines: each '\n' terminates a block.
      final parts = insert.split('\n');

      for (var i = 0; i < parts.length; i++) {
        final text = parts[i];
        final isNewline = i < parts.length - 1;

        if (text.isNotEmpty) {
          final textOp = <String, dynamic>{'insert': text};
          if (attrs != null) {
            // Keep inline attributes (bold, italic, color, etc.)
            final inlineAttrs = Map<String, dynamic>.from(attrs)
              ..remove('header')
              ..remove('blockquote')
              ..remove('list')
              ..remove('align')
              ..remove('code-block')
              ..remove('indent')
              ..remove('direction');
            if (inlineAttrs.isNotEmpty) {
              textOp['attributes'] = inlineAttrs;
            }
          }
          currentOps.add(textOp);
        }

        if (isNewline) {
          // The newline carries block-level attributes.
          final newlineOp = <String, dynamic>{'insert': '\n'};
          if (attrs != null) {
            final blockAttrs = <String, dynamic>{};
            if (attrs.containsKey('header')) {
              blockAttrs['header'] = attrs['header'];
            }
            if (attrs.containsKey('blockquote')) {
              blockAttrs['blockquote'] = attrs['blockquote'];
            }
            if (attrs.containsKey('list')) {
              blockAttrs['list'] = attrs['list'];
            }
            if (attrs.containsKey('align')) {
              blockAttrs['align'] = attrs['align'];
            }
            if (attrs.containsKey('code-block')) {
              blockAttrs['code-block'] = attrs['code-block'];
            }
            if (attrs.containsKey('indent')) {
              blockAttrs['indent'] = attrs['indent'];
            }
            if (attrs.containsKey('direction')) {
              blockAttrs['direction'] = attrs['direction'];
            }
            if (blockAttrs.isNotEmpty) {
              newlineOp['attributes'] = blockAttrs;
            }
          }

          // Determine block type from attributes on the newline.
          final blockType = _resolveBlockType(attrs);
          final meta = _resolveMetadata(attrs);

          currentOps.add(newlineOp);

          blocks.add(_makeBlock(
            entryId: entryId,
            userId: userId,
            position: position++,
            blockType: blockType,
            metadata: meta,
            ops: currentOps,
          ));
          currentOps.clear();
          pendingBlockType = null;
          pendingMeta = {};
        }
      }
    }

    // Flush remaining ops (document without trailing newline).
    if (currentOps.isNotEmpty) {
      blocks.add(_makeBlock(
        entryId: entryId,
        userId: userId,
        position: position++,
        blockType: pendingBlockType ?? 'text',
        metadata: pendingMeta,
        ops: currentOps,
      ));
    }

    return blocks;
  }

  // ── Domain blocks → Delta JSON ──────────────────────────────

  /// Reassembles [EntryBlock] rows back into a Delta ops list.
  static List<dynamic> toDeltaOps(List<EntryBlock> blocks) {
    final ops = <dynamic>[];
    for (final block in blocks) {
      if (block.content == null || block.content!.isEmpty) continue;
      try {
        final blockOps = jsonDecode(block.content!) as List<dynamic>;
        ops.addAll(blockOps);
      } catch (_) {
        // Malformed content — skip gracefully.
      }
    }

    // Ensure the Delta ends with a newline (Quill requirement).
    if (ops.isEmpty) {
      ops.add({'insert': '\n'});
    } else {
      final lastOp = ops.last;
      if (lastOp is Map) {
        final insert = lastOp['insert'];
        if (insert is String && !insert.endsWith('\n')) {
          ops.add({'insert': '\n'});
        }
      }
    }

    return ops;
  }

  // ── Plain text extraction ───────────────────────────────────

  /// Extracts searchable plain text from Delta ops (strips formatting).
  /// Used to maintain the `content` mirror on diary_entries for
  /// search and word count (spec §58).
  static String extractPlainText(List<dynamic> deltaOps) {
    final buffer = StringBuffer();
    for (final raw in deltaOps) {
      if (raw is! Map) continue;
      final insert = raw['insert'];
      if (insert is String) {
        buffer.write(insert);
      } else if (insert is Map && insert.containsKey('divider')) {
        buffer.write('\n---\n');
      }
    }
    return buffer.toString().trim();
  }

  // ── Legacy migration ────────────────────────────────────────

  /// Creates a minimal Delta ops list from plain text (legacy entries
  /// that have no blocks yet).
  static List<dynamic> plainTextToDeltaOps(String text) {
    if (text.isEmpty) {
      return [{'insert': '\n'}];
    }
    // Ensure trailing newline.
    final normalized = text.endsWith('\n') ? text : '$text\n';
    return [{'insert': normalized}];
  }

  // ── Private helpers ─────────────────────────────────────────

  static EntryBlock _makeBlock({
    required String entryId,
    required String userId,
    required int position,
    required String blockType,
    required Map<String, dynamic> metadata,
    required List<Map<String, dynamic>> ops,
  }) {
    return EntryBlock(
      id: AppUuid.generate(),
      userId: userId,
      entryId: entryId,
      blockType: blockType,
      position: position,
      content: jsonEncode(ops),
      metadata: metadata,
    );
  }

  static String _resolveBlockType(Map<String, dynamic>? attrs) {
    if (attrs == null) return 'text';
    if (attrs.containsKey('header')) return 'heading';
    if (attrs['blockquote'] == true) return 'quote';
    return 'text';
  }

  static Map<String, dynamic> _resolveMetadata(Map<String, dynamic>? attrs) {
    if (attrs == null) return const <String, dynamic>{};
    final meta = <String, dynamic>{};
    if (attrs.containsKey('header')) meta['level'] = attrs['header'];
    if (attrs.containsKey('list')) meta['list'] = attrs['list'];
    if (attrs.containsKey('align')) meta['align'] = attrs['align'];
    if (attrs.containsKey('indent')) meta['indent'] = attrs['indent'];
    return meta;
  }
}
