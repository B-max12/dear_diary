import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// User categories (12 defaults seeded per user — spec §10).
@TableIndex(name: 'idx_categories_user', columns: {#userId})
class Categories extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get name => text()();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// User moods (10 defaults seeded per user — spec §8).
@TableIndex(name: 'idx_moods_user', columns: {#userId})
class Moods extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get name => text()();
  TextColumn get icon => text()(); // emoji
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}
