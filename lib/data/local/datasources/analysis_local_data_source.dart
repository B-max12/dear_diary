import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../database/app_database.dart' as local;

/// Drift data source for ai_summaries + ai_insights.
class AnalysisLocalDataSource {
  AnalysisLocalDataSource(this._db);

  final local.AppDatabase _db;

  // ── Summaries ─────────────────────────────────────────────────

  Future<void> upsertSummary(local.AiSummariesCompanion row) async {
    final existing = await (_db.select(_db.aiSummaries)
          ..where((t) =>
              t.userId.equals(row.userId.value) &
              t.summaryType.equals(row.summaryType.value) &
              t.periodStart.equals(row.periodStart.value) &
              t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(1))
        .getSingleOrNull();

    if (existing != null) {
      await (_db.update(_db.aiSummaries)..where((t) => t.id.equals(existing.id)))
          .write(row.copyWith(id: Value(existing.id)));
    } else {
      await _db
          .into(_db.aiSummaries)
          .insert(row, mode: InsertMode.insertOrReplace);
    }
  }

  Future<local.AiSummary?> getSummary(
    String userId,
    String type,
    String isoStart,
  ) =>
      (_db.select(_db.aiSummaries)
            ..where((t) =>
                t.userId.equals(userId) &
                t.summaryType.equals(type) &
                t.periodStart.equals(isoStart) &
                t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
            ..limit(1))
          .getSingleOrNull();

  Stream<List<local.AiSummary>> watchSummaries(String userId) =>
      (_db.select(_db.aiSummaries)
            ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.periodStart)]))
          .watch();

  Future<List<local.AiSummary>> pendingSummaries(String userId) =>
      (_db.select(_db.aiSummaries)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ])))
          .get();

  Future<void> markSummariesSynced(List<String> ids) =>
      (_db.update(_db.aiSummaries)..where((t) => t.id.isIn(ids))).write(
        const local.AiSummariesCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  // ── Insights ──────────────────────────────────────────────────

  Future<void> insertInsight(local.AiInsightsCompanion row) =>
      _db.into(_db.aiInsights).insert(row, mode: InsertMode.insertOrIgnore);

  Stream<List<local.AiInsight>> watchInsights(String userId) =>
      (_db.select(_db.aiInsights)
            ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch();

  Future<List<local.AiInsight>> pendingInsights(String userId) =>
      (_db.select(_db.aiInsights)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ])))
          .get();

  Future<void> markInsightsSynced(List<String> ids) =>
      (_db.update(_db.aiInsights)..where((t) => t.id.isIn(ids))).write(
        const local.AiInsightsCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );
}
