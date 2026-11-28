import 'package:drift/drift.dart';

import '../../../../core/constants/app_constants.dart';

/// Audit + soft-delete + sync-tracking columns shared by all
/// user-owned, synchronizable local tables.
///
/// `syncStatus` is LOCAL-ONLY (the cloud never stores it):
///   local → pending → synced | conflict
mixin JournalColumns on Table {
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  TextColumn get syncStatus =>
      text().withDefault(const Constant(AppConstants.syncStatusLocal))();
}
