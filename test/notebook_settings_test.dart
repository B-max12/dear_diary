import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/domain/entities/notebook_settings.dart';

void main() {
  group('defaults', () {
    test('paper auto, ink darkBrown (vintage default), size M', () {
      const s = NotebookSettings();
      expect(s.paper, PaperChoice.auto);
      expect(s.ink, InkChoice.darkBrown);
      expect(s.size, NotebookFontSize.m);
      expect(s.fontSize, 16);
      expect(s.lineGap, 32);
    });

    test('size maps to font sizes and grid gaps', () {
      expect(const NotebookSettings(size: NotebookFontSize.s).lineGap, 28);
      expect(const NotebookSettings(size: NotebookFontSize.l).lineGap, 36);
    });

    test('value equality', () {
      expect(
        const NotebookSettings().copyWith(paper: PaperChoice.cream),
        const NotebookSettings(paper: PaperChoice.cream),
      );
    });
  });

  group('JSON', () {
    test('round-trips all fields', () {
      const s = NotebookSettings(
        paper: PaperChoice.custom,
        ink: InkChoice.custom,
        size: NotebookFontSize.l,
        customPaperHex: '#EFEFEF',
        customInkHex: '#123456',
      );
      expect(NotebookSettings.fromJson(s.toJson()), s);
    });

    test('invalid values fall back to defaults', () {
      final s = NotebookSettings.fromJson(<String, dynamic>{
        'paper': 'nonsense',
        'ink': 42,
        'size': 'xl',
      });
      expect(s.paper, PaperChoice.auto);
      expect(s.ink, InkChoice.darkBrown);
      expect(s.size, NotebookFontSize.m);
    });
  });

  group('resolvePaper', () {
    const settings = NotebookSettings();

    test('auto follows system brightness', () {
      expect(
        resolvePaper(settings, Brightness.light).page,
        const Color(0xFFF7F1E5),
      );
      expect(
        resolvePaper(settings, Brightness.dark).page,
        const Color(0xFF241F1A),
      );
    });

    test('explicit paper is honored even in dark mode', () {
      final white = resolvePaper(
        const NotebookSettings(paper: PaperChoice.white),
        Brightness.dark,
      );
      expect(white.page, const Color(0xFFFFFFFF));
    });

    test('custom paper derives line and margin colors', () {
      final custom = resolvePaper(
        const NotebookSettings(
          paper: PaperChoice.custom,
          customPaperHex: '#E8F0E8',
        ),
        Brightness.light,
      );
      expect(custom.page, const Color(0xFFE8F0E8));
      expect(custom.line, isNot(custom.page)); // darkened
      expect(custom.margin, isNot(custom.page));
    });

    test('invalid custom hex falls back to classic paper', () {
      final custom = resolvePaper(
        const NotebookSettings(
          paper: PaperChoice.custom,
          customPaperHex: 'zzz',
        ),
        Brightness.light,
      );
      expect(custom.page, const Color(0xFFF7F1E5));
    });
  });

  group('resolveInk', () {
    test('presets map to their colors', () {
      expect(
        resolveInk(const NotebookSettings(ink: InkChoice.blue)),
        const Color(0xFF2F4B7C),
      );
      expect(
        resolveInk(const NotebookSettings(ink: InkChoice.red)),
        const Color(0xFF8C2F2F),
      );
    });

    test('custom ink parses; invalid custom falls back', () {
      expect(
        resolveInk(const NotebookSettings(
          ink: InkChoice.custom,
          customInkHex: '#123456',
        )),
        const Color(0xFF123456),
      );
      expect(
        resolveInk(const NotebookSettings(
          ink: InkChoice.custom,
          customInkHex: 'nope',
        )),
        const Color(0xFF3A2E2A),
      );
    });
  });

  group('hex helpers', () {
    test('tryParseHexColor accepts common formats', () {
      expect(tryParseHexColor('#FFFFFF'), const Color(0xFFFFFFFF));
      expect(tryParseHexColor('ffffff'), const Color(0xFFFFFFFF));
      expect(tryParseHexColor('#FfF'), const Color(0xFFFFFFFF));
      expect(tryParseHexColor('#GGGGGG'), isNull);
      expect(tryParseHexColor('#FFFF'), isNull);
      expect(tryParseHexColor(''), isNull);
    });

    test('normalizeHex expands 3-digit and uppercases', () {
      expect(normalizeHex('abc'), '#AABBCC');
      expect(normalizeHex('#a1b2c3'), '#A1B2C3');
    });
  });
}
