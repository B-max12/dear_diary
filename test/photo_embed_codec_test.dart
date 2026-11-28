import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/utils/document_codec.dart';
import 'package:dear_diary/core/utils/document_search.dart';

void main() {
  test('removes only an exact legacy metadata date at document start', () {
    final cleaned = DocumentCodec.removeLeadingMetadataDate([
      {'insert': 'Sunday, 13 September 2026\nBody\n'},
    ], 'Sunday, 13 September 2026');
    expect(cleaned, [
      {'insert': 'Body\n'},
    ]);

    final preserved = DocumentCodec.removeLeadingMetadataDate([
      {'insert': 'A user-written Sunday, 13 September 2026\n'},
    ], 'Sunday, 13 September 2026');
    expect(preserved.single['insert'],
        'A user-written Sunday, 13 September 2026\n');
  });

  test('dear-photo embed → image block with the media id', () {
    final blocks = DocumentCodec.deltaToBlocks([
      {
        'insert': {'dear-photo': 'media-9'}
      },
      {'insert': '\n'},
    ]);
    expect(blocks.single.type, DocumentCodec.blockImage);
    expect(blocks.single.content, 'media-9');
  });

  test('legacy image key is still accepted on input', () {
    final blocks = DocumentCodec.deltaToBlocks([
      {
        'insert': {'image': 'media-123'}
      },
      {'insert': '\n'},
    ]);
    expect(blocks.single.type, DocumentCodec.blockImage);
    expect(blocks.single.content, 'media-123');
  });

  test('blocksToDelta emits the dear-photo embed key (stable round-trip)', () {
    final delta = [
      {'insert': 'Before'},
      {'insert': '\n'},
      {
        'insert': {'dear-photo': 'media-9'}
      },
      {'insert': '\n'},
      {'insert': 'After'},
      {'insert': '\n'},
    ];
    final back =
        DocumentCodec.blocksToDelta(DocumentCodec.deltaToBlocks(delta));
    expect(back, equals(delta));
  });

  group('offsetOfEmbedInDeltaJson', () {
    test('finds the embed offset (embeds count as one character)', () {
      final ops = [
        {'insert': 'Hello\n'},
        {'insert': 'world '},
        {
          'insert': {'dear-photo': 'm1'}
        },
        {'insert': '\n'},
      ];
      expect(offsetOfEmbedInDeltaJson(ops, 'dear-photo', 'm1'), 12);
    });

    test('returns -1 when absent or a different id', () {
      final ops = [
        {
          'insert': {'dear-photo': 'm2'}
        },
        {'insert': '\n'},
      ];
      expect(offsetOfEmbedInDeltaJson(ops, 'dear-photo', 'm1'), -1);
      expect(offsetOfEmbedInDeltaJson(ops, 'divider', 'hr'), -1);
    });
  });

  group('estimateScrollForOffset', () {
    test('grows with offset, zero at the top', () {
      final a = estimateScrollForOffset(
          charOffset: 0, gap: 32, fontSize: 16, usableWidth: 300);
      final b = estimateScrollForOffset(
          charOffset: 300, gap: 32, fontSize: 16, usableWidth: 300);
      expect(a, 0);
      expect(b, greaterThan(0));
    });
  });
}
