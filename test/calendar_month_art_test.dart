import 'dart:ui' as ui;

import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/presentation/screens/calendar/calendar_month_art.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Classic keeps the existing app bar in every month', () {
    for (var month = 1; month <= 12; month++) {
      expect(calendarMonthAsset(SanctuaryThemeId.classic, DateTime(2027, month)),
          isNull);
    }
  });

  test('Browse the visible month, including leap day and year rollover', () {
    String? resolve(DateTime date) =>
        calendarMonthAsset(SanctuaryThemeId.jadeSerenity, date);
    expect(resolve(DateTime(2026, 13)), endsWith('calendar_01.webp'));
    expect(resolve(DateTime(2027, 0)), endsWith('calendar_12.webp'));
    expect(resolve(DateTime(2028, 2, 29)), resolve(DateTime(2026, 2, 1)));
    expect(
      calendarMonthAsset(SanctuaryThemeId.myWorld, DateTime(2027, 7)),
      'assets/themes/custom/backgrounds/calendar_07.webp',
    );
  });

  test('Every seasonal image is bundled and decodes at its intended size',
      () async {
    final paths = <String>{};
    for (final theme in SanctuaryThemeId.values) {
      if (theme == SanctuaryThemeId.classic) continue;
      for (var month = 1; month <= 12; month++) {
        final path = calendarMonthAsset(theme, DateTime(2027, month))!;
        expect(paths.add(path), isTrue, reason: path);
        final bytes = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List(
          bytes.offsetInBytes, bytes.lengthInBytes,
        ));
        try {
          final frame = await codec.getNextFrame();
          try {
            expect(frame.image.width, 896, reason: path);
            expect(frame.image.height, 376, reason: path);
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    }
    expect(paths.length, 60);
  });
}
