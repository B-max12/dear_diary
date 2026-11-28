import 'package:dear_diary/core/utils/month_grid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('length is always a multiple of 7', () {
    for (var m = 1; m <= 12; m++) {
      expect(MonthGrid.cells(2026, m).length % 7, 0);
    }
  });

  test('January 2026 starts Thursday → 3 leading blanks, 5 weeks', () {
    final cells = MonthGrid.cells(2026, 1);
    expect(cells.length, 35);
    expect(cells.take(3).every((c) => c == null), isTrue);
    expect(cells[3], DateTime(2026, 1, 1));
    expect(cells[33], DateTime(2026, 1, 31));
    expect(cells[34], isNull);
  });

  test('February 2026 (28 days, starts Sunday) → 6 blanks, 5 weeks', () {
    final cells = MonthGrid.cells(2026, 2);
    expect(cells.length, 35);
    expect(cells[6], DateTime(2026, 2, 1));
    expect(cells[33], DateTime(2026, 2, 28));
    expect(cells[34], isNull);
  });

  test('leap February has 29 days', () {
    final cells = MonthGrid.cells(2024, 2);
    expect(cells.whereType<DateTime>().length, 29);
  });

  test('December handles year rollover (month + 1)', () {
    final cells = MonthGrid.cells(2026, 12);
    expect(cells.whereType<DateTime>().length, 31);
    expect(cells.whereType<DateTime>().last, DateTime(2026, 12, 31));
  });

  test('contains every day of the month exactly once, in order', () {
    final cells = MonthGrid.cells(2026, 8);
    final days = cells.whereType<DateTime>().toList();
    expect(days.length, 31);
    for (var i = 0; i < days.length; i++) {
      expect(days[i], DateTime(2026, 8, i + 1));
    }
  });
}
