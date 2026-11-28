import 'package:dear_diary/core/errors/failures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/diary_sync_harness.dart';

void main() {
  group('category CRUD', () {
    test('create adds a custom category and syncs it to the cloud',
        () async {
      await withHarness((h) async {
        await h.lookupRepository.ensureDefaultsFor('user-1');

        final created =
            await h.lookupRepository.createCategory(name: 'Fitness');

        expect(created.isDefault, isFalse);

        final active = await h.lookupRepository.getCategories();
        expect(active.any((c) => c.id == created.id), isTrue);

        await h.engine.syncNow();

        final cloudRow = h.cloud.rowOf('categories', created.id);
        expect(cloudRow, isNotNull);
        expect(cloudRow!['name'], 'Fitness');
        expect(cloudRow['is_default'], isFalse);
      });
    });

    test('rejects empty and duplicate active names (case-insensitive)',
        () async {
      await withHarness(online: false, (h) async {
        await h.lookupRepository.ensureDefaultsFor('user-1');

        expect(
          () => h.lookupRepository.createCategory(name: '   '),
          throwsA(isA<ValidationFailure>()),
        );
        expect(
          () => h.lookupRepository.createCategory(name: ' personal '),
          throwsA(isA<ValidationFailure>()),
        );
      });
    });

    test('rename updates the name and syncs', () async {
      await withHarness((h) async {
        final created =
            await h.lookupRepository.createCategory(name: 'Coding');
        await h.engine.syncNow();

        final renamed =
            await h.lookupRepository.renameCategory(created.id, 'Programming');

        expect(renamed.name, 'Programming');

        await h.engine.syncNow();
        expect(
          h.cloud.rowOf('categories', created.id)!['name'],
          'Programming',
        );
      });
    });

    test('default categories cannot be renamed or deleted', () async {
      await withHarness(online: false, (h) async {
        await h.lookupRepository.ensureDefaultsFor('user-1');
        final personal = (await h.lookupRepository.getCategories())
            .firstWhere((c) => c.name == 'Personal');

        expect(
          () => h.lookupRepository.renameCategory(personal.id, 'Mine'),
          throwsA(isA<ValidationFailure>()),
        );
        expect(
          () => h.lookupRepository.deleteCategory(personal.id),
          throwsA(isA<ValidationFailure>()),
        );
      });
    });

    test('delete with existing entries soft-deletes without orphaning them',
        () async {
      await withHarness(online: false, (h) async {
        final category =
            await h.lookupRepository.createCategory(name: 'Projects');
        final entry = await h.repository.create(
          entryDate: DateTime(2026, 8, 24),
          categoryId: category.id,
        );

        expect(
          await h.lookupRepository.entryCountForCategory(category.id),
          1,
        );

        await h.lookupRepository.deleteCategory(category.id);

        // Active list excludes it (pickers never offer it again)…
        final active = await h.lookupRepository.getCategories();
        expect(active.any((c) => c.id == category.id), isFalse);

        // …but the entry keeps its reference and the name still resolves.
        final updated = await h.repository.getById(entry.id);
        expect(updated!.categoryId, category.id);

        final includingDeleted = await h.lookupRepository
            .watchCategoriesIncludingDeleted()
            .first;
        final resolved =
            includingDeleted.firstWhere((c) => c.id == category.id);
        expect(resolved.name, 'Projects');
      });
    });

    test('a deleted name can be reused by a new category', () async {
      await withHarness(online: false, (h) async {
        final first = await h.lookupRepository.createCategory(name: 'Books');
        await h.lookupRepository.deleteCategory(first.id);

        // Soft-deleted names don't block reuse (partial unique index).
        final second = await h.lookupRepository.createCategory(name: 'Books');
        expect(second.id, isNot(first.id));
      });
    });
  });

  group('mood CRUD', () {
    test('create, rename and delete a custom mood', () async {
      await withHarness(online: false, (h) async {
        final mood =
            await h.lookupRepository.createMood(name: 'Motivated', icon: '💪');
        expect(mood.icon, '💪');
        expect(mood.isDefault, isFalse);

        final renamed =
            await h.lookupRepository.renameMood(mood.id, 'Determined', '🔥');
        expect(renamed.name, 'Determined');
        expect(renamed.icon, '🔥');

        final entry = await h.repository.create(
          entryDate: DateTime(2026, 8, 24),
          moodId: mood.id,
        );
        expect(await h.lookupRepository.entryCountForMood(mood.id), 1);

        await h.lookupRepository.deleteMood(mood.id);

        final active = await h.lookupRepository.getMoods();
        expect(active.any((m) => m.id == mood.id), isFalse);

        // The entry keeps its mood reference (soft delete, no orphaning).
        expect((await h.repository.getById(entry.id))!.moodId, mood.id);
      });
    });

    test('mood names must be unique among active moods', () async {
      await withHarness(online: false, (h) async {
        await h.lookupRepository.ensureDefaultsFor('user-1');
        expect(
          () => h.lookupRepository.createMood(name: 'happy', icon: '🙂'),
          throwsA(isA<ValidationFailure>()),
        );
      });
    });

    test('default moods cannot be renamed or deleted', () async {
      await withHarness(online: false, (h) async {
        await h.lookupRepository.ensureDefaultsFor('user-1');
        final happy = (await h.lookupRepository.getMoods())
            .firstWhere((m) => m.name == 'Happy');

        expect(
          () => h.lookupRepository.renameMood(happy.id, 'Glad', '🙂'),
          throwsA(isA<ValidationFailure>()),
        );
        expect(
          () => h.lookupRepository.deleteMood(happy.id),
          throwsA(isA<ValidationFailure>()),
        );
      });
    });
  });

  group('synchronization', () {
    test('create → rename → delete converge in the cloud (one row)',
        () async {
      await withHarness((h) async {
        final category =
            await h.lookupRepository.createCategory(name: 'Coding');
        await h.engine.syncNow();
        expect(
            h.cloud.rowOf('categories', category.id)!['name'], 'Coding');

        await h.lookupRepository.renameCategory(category.id, 'Programming');
        await h.engine.syncNow();
        expect(h.cloud.rowOf('categories', category.id)!['name'],
            'Programming');

        await h.lookupRepository.deleteCategory(category.id);
        await h.engine.syncNow();

        final row = h.cloud.rowOf('categories', category.id)!;
        expect(row['deleted_at'], isNotNull);

        // Upserts by id → never duplicates.
        final rows = h.cloud
            .rowsOf('categories')
            .where((r) => r['id'] == category.id)
            .toList();
        expect(rows, hasLength(1));
      });
    });

    test('mutations work offline and sync after reconnecting', () async {
      await withHarness(online: false, (h) async {
        final category =
            await h.lookupRepository.createCategory(name: 'Offline Cat');
        await h.lookupRepository.renameCategory(category.id, 'Offline Renamed');

        // Nothing reached the cloud while offline.
        expect(
          h.cloud
              .rowsOf('categories')
              .where((r) => r['id'] == category.id),
          isEmpty,
        );

        h.connectivity.online = true;
        await h.engine.syncNow();

        expect(
          h.cloud.rowOf('categories', category.id)!['name'],
          'Offline Renamed',
        );
      });
    });
  });
}
