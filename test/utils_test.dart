import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/utils/app_uuid.dart';
import 'package:dear_diary/core/utils/date_iso.dart';

void main() {
  group('DateIso', () {
    test('formats dates as yyyy-MM-dd', () {
      expect(DateIso.format(DateTime(2026, 8, 24)), '2026-08-24');
      expect(DateIso.format(DateTime(2026, 12, 1)), '2026-12-01');
    });

    test('round-trips through parse', () {
      final original = DateTime(2026, 8, 24);
      final parsed = DateIso.parse(DateIso.format(original));
      expect(parsed.year, original.year);
      expect(parsed.month, original.month);
      expect(parsed.day, original.day);
    });

    test('ISO dates sort chronologically as text', () {
      final dates = ['2026-08-24', '2026-07-31', '2026-12-01'];
      final sorted = [...dates]..sort();
      expect(sorted, ['2026-07-31', '2026-08-24', '2026-12-01']);
    });
  });

  group('AppUuid', () {
    test('generates valid v4 UUID strings', () {
      final uuid = AppUuid.generate();
      expect(
        uuid,
        matches(RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')),
      );
    });

    test('generates unique ids', () {
      expect(AppUuid.generate(), isNot(AppUuid.generate()));
    });
  });
}
