import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/date_iso.dart';
import '../../core/utils/session_reader.dart';
import '../../domain/entities/diary_analysis.dart';
import '../../domain/repositories/analysis_repository.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/analysis_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'analysis_mappers.dart';

class AnalysisRepositoryImpl implements AnalysisRepository, SyncPusher {
  AnalysisRepositoryImpl({
    required AnalysisLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
    int batchSize = 50,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger,
        _batchSize = batchSize;

  final AnalysisLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;
  final int _batchSize;

  @override
  Future<void> save(DiaryAnalysis analysis) async {
    final userId = _requireUserId();
    final now = DateTime.now();

    await _local.upsertSummary(local.AiSummariesCompanion.insert(
      id: analysis.id.isEmpty ? AppUuid.generate() : analysis.id,
      userId: userId,
      summaryType: analysis.type,
      periodStart: DateIso.format(analysis.periodStart),
      periodEnd: DateIso.format(analysis.periodEnd),
      content: analysis.summary,
      provider: Value(analysis.provider),
      model: Value(analysis.model),
      sourceUpdatedAt: Value(analysis.sourceUpdatedAt),
      metadata: Value(jsonEncode(analysis.toMetadataJson())),
      createdAt: Value(analysis.createdAt),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    _trigger.scheduleSync();
  }

  @override
  Future<void> saveInsights(List<DiaryInsight> insights) async {
    final userId = _requireUserId();
    final now = DateTime.now();

    for (final insight in insights) {
      await _local.insertInsight(local.AiInsightsCompanion.insert(
        id: insight.id.isEmpty ? AppUuid.generate() : insight.id,
        userId: userId,
        topic: insight.topic,
        frequency: Value(insight.frequency),
        period: Value(insight.period),
        confidence: Value(insight.confidence),
        metadata: const Value('{}'),
        createdAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ));
    }

    _trigger.scheduleSync();
  }

  @override
  Future<DiaryAnalysis?> get({
    required String type,
    required DateTime periodStart,
    required DateTime periodEnd,
  }) async {
    final userId = _session.currentUserId;
    if (userId == null) return null;

    final row = await _local.getSummary(
      userId,
      type,
      DateIso.format(periodStart),
    );
    return row == null ? null : AnalysisMappers.summaryToDomain(row);
  }

  @override
  Stream<List<DiaryAnalysis>> watchAll() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();

    return _local.watchSummaries(userId).map(
        (rows) => rows.map(AnalysisMappers.summaryToDomain).toList());
  }

  @override
  Stream<List<DiaryInsight>> watchInsights() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();

    return _local.watchInsights(userId).map((rows) => rows
        .map((row) => DiaryInsight(
              id: row.id,
              userId: row.userId,
              topic: row.topic,
              frequency: row.frequency,
              period: row.period,
              confidence: row.confidence,
              createdAt: row.createdAt,
            ))
        .toList());
  }

  // ── Sync (SyncPusher) ─────────────────────────────────────────

  @override
  Future<void> sync() => _trigger.syncNow();

  @override
  Future<int> pushPending() async {
    final userId = _session.currentUserId;
    if (userId == null) return 0;
    var pushed = 0;

    final summaries = await _local.pendingSummaries(userId);
    if (summaries.isNotEmpty) {
      for (var i = 0; i < summaries.length; i += _batchSize) {
        final batch = summaries.skip(i).take(_batchSize).toList();
        await _cloud.upsert(
          'ai_summaries',
          batch.map(AnalysisMappers.summaryCloudJson).toList(),
        );
        await _local.markSummariesSynced(batch.map((s) => s.id).toList());
        pushed += batch.length;
      }
    }

    final insights = await _local.pendingInsights(userId);
    if (insights.isNotEmpty) {
      for (var i = 0; i < insights.length; i += _batchSize) {
        final batch = insights.skip(i).take(_batchSize).toList();
        await _cloud.upsert(
          'ai_insights',
          batch.map(AnalysisMappers.insightCloudJson).toList(),
        );
        await _local.markInsightsSynced(batch.map((i) => i.id).toList());
        pushed += batch.length;
      }
    }

    return pushed;
  }

  String _requireUserId() {
    final userId = _session.currentUserId;
    if (userId == null) {
      throw const AuthFailure('You must be signed in first.');
    }
    return userId;
  }
}
