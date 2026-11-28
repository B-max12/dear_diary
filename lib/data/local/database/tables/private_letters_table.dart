import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// Private letters to God — kept SEPARATE from diary entries (spec §68).
/// Hidden from normal diary feed, search, statistics and AI by default.
/// Content gets app-level encryption in Task 17.
@TableIndex(name: 'idx_private_letters_user_date', columns: {#userId, #letterDate})
class PrivateLetters extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  /// ISO yyyy-MM-dd.
  TextColumn get letterDate => text()();
  TextColumn get title => text().nullable()();
  TextColumn get content => text().nullable()();
  BoolColumn get isEncrypted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}
