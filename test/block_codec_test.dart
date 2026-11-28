import 'package:dear_diary/core/utils/block_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BlockCodec', () {
    const userId = 'user-1';
    const entryId = 'entry-1';

    group('fromDeltaJson', () {
      test('empty Delta → single trailing-newline block', () {
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: [{'insert': '\n'}],
        );
        expect(blocks.length, 1);
        expect(blocks.first.blockType, 'text');
      });

      test('plain text paragraph → single text block', () {
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: [
            {'insert': 'Hello world\n'},
          ],
        );
        expect(blocks.length, 1);
        expect(blocks.first.blockType, 'text');
        expect(blocks.first.position, 0);
        expect(blocks.first.entryId, entryId);
        expect(blocks.first.userId, userId);
      });

      test('heading → heading block with correct level', () {
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: [
            {'insert': 'Title'},
            {
              'insert': '\n',
              'attributes': {'header': 1},
            },
          ],
        );
        expect(blocks.length, 1);
        expect(blocks.first.blockType, 'heading');
        expect(blocks.first.metadata['level'], 1);
      });

      test('H2 heading → level 2', () {
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: [
            {'insert': 'Subtitle'},
            {
              'insert': '\n',
              'attributes': {'header': 2},
            },
          ],
        );
        expect(blocks.first.metadata['level'], 2);
      });

      test('blockquote → quote block', () {
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: [
            {'insert': 'A wise thought'},
            {
              'insert': '\n',
              'attributes': {'blockquote': true},
            },
          ],
        );
        expect(blocks.length, 1);
        expect(blocks.first.blockType, 'quote');
      });

      test('divider embed → divider block', () {
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: [
            {
              'insert': {'divider': true},
            },
          ],
        );
        expect(blocks.length, 1);
        expect(blocks.first.blockType, 'divider');
      });

      test('list items → text blocks with list metadata', () {
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: [
            {'insert': 'Item 1'},
            {
              'insert': '\n',
              'attributes': {'list': 'bullet'},
            },
            {'insert': 'Item 2'},
            {
              'insert': '\n',
              'attributes': {'list': 'bullet'},
            },
          ],
        );
        expect(blocks.length, 2);
        expect(blocks[0].blockType, 'text');
        expect(blocks[0].metadata['list'], 'bullet');
        expect(blocks[1].metadata['list'], 'bullet');
      });

      test('mixed document → correct block sequence', () {
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: [
            {'insert': 'My Day'},
            {
              'insert': '\n',
              'attributes': {'header': 1},
            },
            {'insert': 'Had a great time today.\n'},
            {
              'insert': {'divider': true},
            },
            {'insert': 'A quote from someone'},
            {
              'insert': '\n',
              'attributes': {'blockquote': true},
            },
          ],
        );
        expect(blocks.length, 4);
        expect(blocks[0].blockType, 'heading');
        expect(blocks[1].blockType, 'text');
        expect(blocks[2].blockType, 'divider');
        expect(blocks[3].blockType, 'quote');

        // Positions are sequential.
        for (var i = 0; i < blocks.length; i++) {
          expect(blocks[i].position, i);
        }
      });
    });

    group('toDeltaOps', () {
      test('round-trips: blocks → ops → blocks have same types & count', () {
        final originalOps = [
          {'insert': 'Title'},
          {
            'insert': '\n',
            'attributes': {'header': 1},
          },
          {'insert': 'Body text\n'},
        ];
        final blocks = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: originalOps,
        );
        final reconstructed = BlockCodec.toDeltaOps(blocks);

        // Re-parse and check same structure.
        final blocks2 = BlockCodec.fromDeltaJson(
          entryId: entryId,
          userId: userId,
          deltaOps: reconstructed,
        );
        expect(blocks2.length, blocks.length);
        for (var i = 0; i < blocks.length; i++) {
          expect(blocks2[i].blockType, blocks[i].blockType);
        }
      });

      test('empty blocks list → single newline op', () {
        final ops = BlockCodec.toDeltaOps([]);
        expect(ops.length, 1);
        expect((ops.first as Map)['insert'], '\n');
      });
    });

    group('extractPlainText', () {
      test('strips formatting, keeps text', () {
        final text = BlockCodec.extractPlainText([
          {
            'insert': 'Bold text',
            'attributes': {'bold': true},
          },
          {'insert': ' and normal\n'},
        ]);
        expect(text, 'Bold text and normal');
      });

      test('divider → horizontal rule text', () {
        final text = BlockCodec.extractPlainText([
          {'insert': 'Before\n'},
          {
            'insert': {'divider': true},
          },
          {'insert': 'After\n'},
        ]);
        expect(text, contains('---'));
        expect(text, contains('Before'));
        expect(text, contains('After'));
      });

      test('empty ops → empty string', () {
        expect(BlockCodec.extractPlainText([]), '');
      });
    });

    group('plainTextToDeltaOps', () {
      test('empty text → single newline', () {
        final ops = BlockCodec.plainTextToDeltaOps('');
        expect(ops.length, 1);
        expect((ops.first as Map)['insert'], '\n');
      });

      test('plain text → insert op with trailing newline', () {
        final ops = BlockCodec.plainTextToDeltaOps('Hello world');
        expect(ops.length, 1);
        expect((ops.first as Map)['insert'], 'Hello world\n');
      });

      test('text already ending with newline → no double newline', () {
        final ops = BlockCodec.plainTextToDeltaOps('Hello\n');
        expect((ops.first as Map)['insert'], 'Hello\n');
      });
    });
  });
}
