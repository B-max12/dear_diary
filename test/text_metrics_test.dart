import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/utils/text_metrics.dart';

void main() {
  test('empty text has zero words', () {
    expect(TextMetrics.countWords(''), 0);
    expect(TextMetrics.countWords('   '), 0);
  });

  test('counts simple words', () {
    expect(TextMetrics.countWords('one two three'), 3);
  });

  test('collapses repeated whitespace', () {
    expect(TextMetrics.countWords('  one\t two \n three  '), 3);
  });
}
