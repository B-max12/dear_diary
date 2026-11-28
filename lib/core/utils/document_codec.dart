import 'dart:convert';

/// Represents a serialized block for document codec conversion.
class EncodedBlock {
  const EncodedBlock({
    required this.type,
    this.content,
    this.metadata = const <String, dynamic>{},
  });

  final String type;
  final String? content;
  final Map<String, dynamic> metadata;

  @override
  bool operator ==(Object other) =>
      other is EncodedBlock &&
      other.type == type &&
      other.content == content;

  @override
  int get hashCode => Object.hash(type, content);
}

/// Converts between delta JSON ops and serialized blocks.
abstract final class DocumentCodec {
  static const String blockText = 'text';
  static const String blockHeading = 'heading';
  static const String blockQuote = 'quote';
  static const String blockDivider = 'divider';
  static const String blockImage = 'image';
  static const String blockAudio = 'audio';

  /// Editor embed key for photo blocks (Task 10). The persisted block
  /// type stays 'image' (schema CHECK constraint); the legacy 'image'
  /// embed key is still accepted on INPUT, emission uses this key.
  static const String photoEmbedKey = 'dear-photo';

  /// Editor embed key for audio blocks (Task 11). Persisted block type
  /// stays 'audio' (schema CHECK); legacy 'audio' key accepted on INPUT.
  static const String audioEmbedKey = 'dear-audio';

  static List<dynamic> plainTextToDeltaJson(String text) {
    if (text.isEmpty) {
      return [
        {'insert': '\n'}
      ];
    }
    final normalized = text.endsWith('\n') ? text : '$text\n';
    return [
      {'insert': normalized}
    ];
  }

  /// Removes only the exact, legacy metadata date that was once injected as
  /// the first editable paragraph. This deliberately never searches later
  /// paragraphs, so user-written dates remain intact.
  static List<dynamic> removeLeadingMetadataDate(
    List<dynamic> ops,
    String metadataDate,
  ) {
    if (ops.isEmpty) return ops;
    final first = ops.first;
    if (first is! Map || first['insert'] is! String) return ops;
    final text = first['insert'] as String;
    if (text == '$metadataDate\n') return List<dynamic>.from(ops.skip(1));
    if (text.startsWith('$metadataDate\n')) {
      return [
        {'insert': text.substring(metadataDate.length + 1)},
        ...ops.skip(1),
      ];
    }
    return ops;
  }

  static List<dynamic> blocksToDelta(List<EncodedBlock> blocks) {
    final ops = <dynamic>[];
    for (final block in blocks) {
      switch (block.type) {
        case blockHeading:
          final level = block.metadata['level'] ?? 1;
          ops.add({'insert': block.content ?? ''});
          ops.add({
            'insert': '\n',
            'attributes': {'header': level},
          });
        case blockQuote:
          ops.add({'insert': block.content ?? ''});
          ops.add({
            'insert': '\n',
            'attributes': {'blockquote': true},
          });
        case blockDivider:
          ops.add({
            'insert': <String, dynamic>{'divider': 'hr'},
          });
          ops.add({'insert': '\n'});
        case blockImage:
          ops.add({
            'insert': <String, dynamic>{photoEmbedKey: block.content ?? ''},
          });
          ops.add({'insert': '\n'});
        case blockAudio:
          ops.add({
            'insert': <String, dynamic>{audioEmbedKey: block.content ?? ''},
          });
          ops.add({'insert': '\n'});
        case blockText:
        default:
          if (block.content != null && block.content!.isNotEmpty) {
            // Check if content is encoded json ops
            if (block.content!.startsWith('[') && block.content!.endsWith(']')) {
              try {
                final decoded = jsonDecode(block.content!) as List<dynamic>;
                ops.addAll(decoded);
                continue;
              } catch (_) {}
            }
            final text = block.content!;
            ops.add({'insert': text});
            if (!text.endsWith('\n')) {
              final attrs = <String, dynamic>{};
              if (block.metadata.containsKey('list')) {
                attrs['list'] = block.metadata['list'];
              }
              if (block.metadata.containsKey('align')) {
                attrs['align'] = block.metadata['align'];
              }
              ops.add({
                'insert': '\n',
                if (attrs.isNotEmpty) 'attributes': attrs,
              });
            }
          }
      }
    }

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

  static List<EncodedBlock> deltaToBlocks(List<dynamic> ops) {
    final blocks = <EncodedBlock>[];
    final currentText = StringBuffer();
    var lastWasEmbed = false;

    for (final raw in ops) {
      if (raw is! Map) continue;
      final op = Map<String, dynamic>.from(raw);
      final insert = op['insert'];

      if (insert is Map) {
        if (currentText.isNotEmpty) {
          blocks.add(EncodedBlock(
            type: blockText,
            content: currentText.toString(),
          ));
          currentText.clear();
        }

        for (final entry in insert.entries) {
          final block = _embedBlock(entry.key, entry.value);
          if (block != null) {
            blocks.add(block);
            lastWasEmbed = true;
          }
        }
        continue;
      }

      if (insert is! String) continue;

      var textToProcess = insert;
      if (lastWasEmbed && textToProcess.startsWith('\n')) {
        textToProcess = textToProcess.substring(1);
      }
      lastWasEmbed = false;
      if (textToProcess.isEmpty) continue;

      final attrs = op['attributes'] as Map<String, dynamic>?;
      final parts = textToProcess.split('\n');

      for (var i = 0; i < parts.length; i++) {
        final text = parts[i];
        final isNewline = i < parts.length - 1;

        if (text.isNotEmpty) {
          currentText.write(text);
        }

        if (isNewline) {
          final content = currentText.toString();
          currentText.clear();

          if (attrs != null && attrs.containsKey('header')) {
            blocks.add(EncodedBlock(
              type: blockHeading,
              content: content,
              metadata: {'level': attrs['header']},
            ));
          } else if (attrs != null && attrs['blockquote'] == true) {
            blocks.add(EncodedBlock(
              type: blockQuote,
              content: content,
            ));
          } else {
            final meta = <String, dynamic>{};
            if (attrs != null && attrs.containsKey('list')) {
              meta['list'] = attrs['list'];
            }
            if (attrs != null && attrs.containsKey('align')) {
              meta['align'] = attrs['align'];
            }
            blocks.add(EncodedBlock(
              type: blockText,
              content: content,
              metadata: meta,
            ));
          }
        }
      }
    }

    if (currentText.isNotEmpty) {
      blocks.add(EncodedBlock(
        type: blockText,
        content: currentText.toString(),
      ));
    }

    return blocks;
  }

  static EncodedBlock? _embedBlock(String key, dynamic data) {
    switch (key) {
      case 'divider':
        return const EncodedBlock(type: blockDivider);
      case blockImage:
      case photoEmbedKey:
        return EncodedBlock(
          type: blockImage,
          content: data is String ? data : null,
          metadata:
              data is Map ? Map<String, dynamic>.from(data) : const {},
        );
      case blockAudio:
      case audioEmbedKey:
        return EncodedBlock(
          type: blockAudio,
          content: data is String ? data : null,
          metadata:
              data is Map ? Map<String, dynamic>.from(data) : const {},
        );
      default:
        return null;
    }
  }
}
