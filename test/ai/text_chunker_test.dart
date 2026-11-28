import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/core/utils/text_chunker.dart';

void main() {
  group('TextChunker Tests', () {
    test('returns empty string chunk for empty content', () {
      expect(TextChunker.chunk(''), equals(['']));
      expect(TextChunker.chunk('   \n  '), equals(['']));
    });

    test('returns single chunk when text is below target words', () {
      const text = 'Today was a calm and peaceful day in the garden.';
      final chunks = TextChunker.chunk(text, targetWords: 50);
      expect(chunks.length, equals(1));
      expect(chunks.first, equals(text));
    });

    test('creates overlapping chunks for long text', () {
      final words = List.generate(200, (i) => 'word$i').join(' ');
      final chunks = TextChunker.chunk(words, targetWords: 50, overlapWords: 10);
      expect(chunks.length, greaterThan(1));
      // Verify overlap: last words of chunk 0 appear in chunk 1
      final chunk0Words = chunks[0].split(' ');
      final chunk1Words = chunks[1].split(' ');
      final overlap = chunk0Words.sublist(chunk0Words.length - 10);
      for (final w in overlap) {
        expect(chunk1Words.contains(w), isTrue);
      }
    });

    test('extracts plain text from Quill Delta JSON', () {
      const deltaJson = '[{"insert":"Hello world!\\n"},{"insert":"Second paragraph."}]';
      final extracted = TextChunker.extractPlainText(deltaJson);
      expect(extracted, equals('Hello world!\nSecond paragraph.'));
    });
  });
}
