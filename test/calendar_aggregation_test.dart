import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/data/local/database/app_database.dart';
import 'package:dear_diary/domain/entities/calendar_day.dart';

import 'helpers/diary_sync_harness.dart';

void main() {
  test('empty month → no aggregates', () async {
    await withHarness(online: false, (h) async {
      final days = await h.repository.watchCalendarMonth(2026, 7).first;
      expect(days, isEmpty);
    });
  });

  test('multiple entries on one day → single day with entryCount',
      () async {
    await withHarness(online: false, (h) async {
      await h.repository
          .create(entryDate: DateTime(2026, 8, 24), title: 'a');
      await h.repository
          .create(entryDate: DateTime(2026, 8, 24), title: 'b');
      await h.repository
          .create(entryDate: DateTime(2026, 8, 25), title: 'c');

      final days = await h.repository.watchCalendarMonth(2026, 8).first;
      expect(days, hasLength(2));
      expect(days.firstWhere((d) => d.date.day == 24).entryCount, 2);
      expect(days.firstWhere((d) => d.date.day == 25).entryCount, 1);
    });
  });

  test('mood indicator = most recently created entry of the day',
      () async {
    await withHarness(online: false, (h) async {
      await h.lookupRepository.ensureDefaultsFor('user-1');
      final moods = await h.lookupRepository.getMoods();
      final happy = moods.firstWhere((m) => m.name == 'Happy');
      final sad = moods.firstWhere((m) => m.name == 'Sad');

      await h.repository
          .create(entryDate: DateTime(2026, 8, 24), moodId: happy.id);
      // Distinct createdAt (sort must be deterministic).
      await Future<void>.delayed(const Duration(milliseconds: 15));
      await h.repository
          .create(entryDate: DateTime(2026, 8, 24), moodId: sad.id);

      final days = await h.repository.watchCalendarMonth(2026, 8).first;
      expect(days.single.moodId, sad.id); // latest wins
    });
  });

  test('soft-deleted entries are excluded (spec edge case)', () async {
    await withHarness(online: false, (h) async {
      final entry =
          await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.repository.delete(entry.id);

      final days = await h.repository.watchCalendarMonth(2026, 8).first;
      expect(days, isEmpty);
    });
  });

  test('media attached to an entry is reflected in hasMedia', () async {
    await withHarness(online: false, (h) async {
      final entry =
          await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.db.into(h.db.media).insert(MediaCompanion.insert(
            id: 'm-1',
            userId: 'user-1',
            type: 'photo',
            storagePath: 'user-1/photos/x.jpg',
            entryId: Value(entry.id),
          ));

      final days = await h.repository.watchCalendarMonth(2026, 8).first;
      expect(days.single.hasMedia, isTrue);
    });
  });

  test('month boundaries include first & last day, exclude neighbours',
      () async {
    await withHarness(online: false, (h) async {
      await h.repository.create(entryDate: DateTime(2026, 8, 1));
      await h.repository.create(entryDate: DateTime(2026, 8, 31));
      await h.repository.create(entryDate: DateTime(2026, 7, 31));
      await h.repository.create(entryDate: DateTime(2026, 9, 1));

      final days = await h.repository.watchCalendarMonth(2026, 8).first;
      expect(days, hasLength(2));
      expect(days.first.date, DateTime(2026, 8, 1));
      expect(days.last.date, DateTime(2026, 8, 31));
    });
  });

  test('watch re-emits when an entry is added', () async {
    await withHarness(online: false, (h) async {
      final emitted = <List<CalendarDay>>[];
      final sub =
          h.repository.watchCalendarMonth(2026, 8).listen(emitted.add);
      await h.settle();

      await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.settle();

      expect(emitted.last, hasLength(1));
      expect(emitted.last.single.entryCount, 1);
      await sub.cancel();
    });
  });
}
