import 'package:dear_diary/core/utils/deterministic_uuid.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/diary_sync_harness.dart';

void main() {
  test('ensureDefaultsFor seeds 12 categories and 10 moods, then syncs',
      () async {
    await withHarness((h) async {
      await h.settle();
      await h.lookupRepository.ensureDefaultsFor('user-1');

      final cats = await h.db.select(h.db.categories).get();
      final moods = await h.db.select(h.db.moods).get();
      expect(cats, hasLength(12));
      expect(moods, hasLength(10));
      expect(cats.every((c) => c.isDefault), isTrue);

      // Deterministic ids — identical on every device.
      final personal = cats.firstWhere((c) => c.name == 'Personal');
      expect(personal.id, DeterministicUuid.v3('category', 'user-1/Personal'));

      await h.engine.syncNow();

      expect(h.cloud.rowsOf('categories'), hasLength(12));
      expect(h.cloud.rowsOf('moods'), hasLength(10));

      final synced = await h.db.select(h.db.categories).get();
      expect(synced.every((c) => c.syncStatus == 'synced'), isTrue);
    });
  });

  test('seeding twice never duplicates rows or cloud records', () async {
    await withHarness((h) async {
      await h.settle();
      await h.lookupRepository.ensureDefaultsFor('user-1');
      await h.engine.syncNow();
      await h.engine.syncNow();
      expect(h.cloud.callsFor('categories'), 1);

      // Second run (next app launch) re-announces defaults —
      // upserts converge, never duplicate.
      await h.lookupRepository.ensureDefaultsFor('user-1');
      await h.engine.syncNow();

      final cats = await h.db.select(h.db.categories).get();
      expect(cats, hasLength(12));
      expect(h.cloud.rowsOf('categories'), hasLength(12));
      expect(h.cloud.callsFor('categories'), 2);
    });
  });

  test('lookups sync BEFORE diary entries (FK-safe order)', () async {
    await withHarness((h) async {
      await h.lookupRepository.ensureDefaultsFor('user-1');
      final entry = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        categoryId: DeterministicUuid.v3('category', 'user-1/Personal'),
      );

      await h.engine.syncNow();

      // The referenced category exists in the cloud → FK safe.
      expect(
        h.cloud.rowOf('categories', entry.categoryId!),
        isNotNull,
      );
      expect(h.cloud.rowOf('diary_entries', entry.id), isNotNull);
    });
  });

  test('watchMoods emits the seeded defaults', () async {
    await withHarness((h) async {
      await h.lookupRepository.ensureDefaultsFor('user-1');

      final first = await h.lookupRepository.watchMoods().first;
      expect(first, hasLength(10));
      expect(first.map((m) => m.name), contains('Happy'));
    });
  });
}
