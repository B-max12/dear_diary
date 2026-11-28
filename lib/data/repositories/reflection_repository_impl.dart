import 'dart:async';

import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/date_iso.dart';
import '../../core/utils/session_reader.dart';
import '../../domain/entities/daily_reflection.dart';
import '../../domain/entities/resolved_reflection.dart';
import '../../domain/repositories/reflection_repository.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/reflection_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'reflection_mappers.dart';

class ReflectionRepositoryImpl implements ReflectionRepository, SyncPusher {
  ReflectionRepositoryImpl({
    required ReflectionLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
    int batchSize = 50,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger,
        _batchSize = batchSize;

  final ReflectionLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;
  final int _batchSize;

  @override
  Future<void> ensureContentSeeded() => _local.ensureContentSeeded();

  @override
  Future<void> saveResponse({
    required DateTime date,
    required String type,
    required String contentId,
    required String response,
  }) async {
    final userId = _requireUserId();
    final now = DateTime.now();
    final dateIso = DateIso.format(date);

    if (type == 'quran') {
      await _local.upsertQuran(local.QuranReflectionsCompanion(
        id: Value(AppUuid.generate()),
        userId: Value(userId),
        reflectionDate: Value(dateIso),
        verseId: Value(contentId),
        response: Value(response.trim()),
        createdAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ));
    } else {
      await _local.upsertDaily(local.DailyReflectionsCompanion(
        id: Value(AppUuid.generate()),
        userId: Value(userId),
        reflectionDate: Value(dateIso),
        reflectionType: Value(type),
        contentId: Value(contentId),
        response: Value(response.trim()),
        createdAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ));
    }

    _trigger.scheduleSync();
  }

  // ── History (Task 16) ─────────────────────────────────────────

  @override
  Stream<List<ResolvedReflection>> watchHistory() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();

    late final StreamController<List<ResolvedReflection>> controller;
    StreamSubscription? sub1;
    StreamSubscription? sub2;
    List<local.DailyReflection> lastDaily = const [];
    List<local.QuranReflection> lastQuran = const [];

    Future<void> emit() async {
      final quoteMap = await _quoteMap();
      final puzzleMap = await _puzzleMap();
      final verseMap = await _verseMap();

      final all = <ResolvedReflection>[
        for (final row in lastDaily)
          ResolvedReflection(
            date: DateIso.parse(row.reflectionDate),
            type: row.reflectionType,
            response: row.response,
            contentId: row.contentId ?? '',
            quote: quoteMap[row.contentId]?.$1,
            quoteAuthor: quoteMap[row.contentId]?.$2,
            puzzle: puzzleMap[row.contentId]?.$1,
          ),
        for (final row in lastQuran)
          ResolvedReflection(
            date: DateIso.parse(row.reflectionDate),
            type: 'quran',
            response: row.response,
            contentId: row.verseId ?? '',
            verseReference: verseMap[row.verseId]?.$1,
            verseTranslation: verseMap[row.verseId]?.$2,
          ),
      ];

      all.sort((a, b) {
        final dateCompare = b.date.compareTo(a.date);
        if (dateCompare != 0) return dateCompare;
        return a.type.compareTo(b.type);
      });

      if (!controller.isClosed) {
        controller.add(all);
      }
    }

    controller = StreamController<List<ResolvedReflection>>(
      onListen: () {
        sub1 = _local.watchAllDaily(userId).listen((daily) {
          lastDaily = daily;
          emit();
        });
        sub2 = _local.watchAllQuran(userId).listen((quran) {
          lastQuran = quran;
          emit();
        });
      },
      onCancel: () {
        sub1?.cancel();
        sub2?.cancel();
      },
    );

    return controller.stream;
  }

  // ── Content maps (cheap after seeding) ─────────────────────────

  Future<Map<String, (String?, String?)>> _quoteMap() async {
    final rows = await _local.allQuotes();
    return {
      for (final row in rows) row.id: (row.quote, row.author),
    };
  }

  Future<Map<String, (String?, String?)>> _puzzleMap() async {
    final rows = await _local.allPuzzles();
    return {
      for (final row in rows) row.id: (row.puzzle, null),
    };
  }

  Future<Map<String, (String?, String?)>> _verseMap() async {
    final rows = await _local.allVerses();
    return {
      for (final row in rows)
        row.id: (
          'Surah ${row.surahName} (${row.surahNumber}:${row.ayahNumber})',
          row.translation,
        ),
    };
  }

  @override
  Future<DailyReflection?> getDailyReflection(DateTime date, String type) async {
    final userId = _session.currentUserId ?? 'local_user';
    final row = await _local.getDaily(userId, DateIso.format(date), type);
    return row == null ? null : ReflectionMappers.toDailyDomain(row);
  }

  @override
  Future<QuranReflection?> getQuranReflection(DateTime date) async {
    final userId = _session.currentUserId ?? 'local_user';
    final row = await _local.getQuran(userId, DateIso.format(date));
    return row == null ? null : ReflectionMappers.toQuranDomain(row);
  }

  // ── Sync (SyncPusher) ─────────────────────────────────────────

  @override
  Future<void> sync() => _trigger.syncNow();

  @override
  Future<int> pushPending() async {
    final userId = _session.currentUserId;
    if (userId == null) return 0;

    var pushed = 0;

    final pendingDaily = await _local.pendingDaily(userId);
    if (pendingDaily.isNotEmpty) {
      for (var i = 0; i < pendingDaily.length; i += _batchSize) {
        final batch = pendingDaily.skip(i).take(_batchSize).toList();
        try {
          await _cloud.upsert(
            'daily_reflections',
            batch.map(ReflectionMappers.toDailyCloudJson).toList(),
          );
          await _local.markDailySynced(batch.map((r) => r.id).toList());
          pushed += batch.length;
        } catch (e) {
          if (e.toString().contains('does not exist') ||
              e.toString().contains('42P01') ||
              e.toString().contains('PGRST204')) {
            break;
          }
          rethrow;
        }
      }
    }

    final pendingQuran = await _local.pendingQuran(userId);
    if (pendingQuran.isNotEmpty) {
      for (var i = 0; i < pendingQuran.length; i += _batchSize) {
        final batch = pendingQuran.skip(i).take(_batchSize).toList();
        try {
          await _cloud.upsert(
            'quran_reflections',
            batch.map(ReflectionMappers.toQuranCloudJson).toList(),
          );
          await _local.markQuranSynced(batch.map((r) => r.id).toList());
          pushed += batch.length;
        } catch (e) {
          if (e.toString().contains('does not exist') ||
              e.toString().contains('42P01') ||
              e.toString().contains('PGRST204')) {
            break;
          }
          rethrow;
        }
      }
    }

    return pushed;
  }

  String _requireUserId() {
    return _session.currentUserId ?? 'local_user';
  }
}
