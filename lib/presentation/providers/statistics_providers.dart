import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/diary_local_data_source.dart';
import '../../data/local/datasources/media_local_data_source.dart';
import '../../data/repositories/statistics_repository_impl.dart';
import '../../domain/entities/diary_statistics.dart';
import '../../domain/repositories/statistics_repository.dart';
import '../../domain/services/statistics_calculator.dart';
import 'app_providers.dart';
import 'diary_providers.dart';
import 'session_provider.dart';

/// Read-only analytics repository (no sync registration — spec Task 13).
final Provider<StatisticsRepository> statisticsRepositoryProvider =
    Provider<StatisticsRepository>((ref) {
  return StatisticsRepositoryImpl(
    diaryLocal: DiaryLocalDataSource(ref.watch(appDatabaseProvider)),
    mediaLocal: MediaLocalDataSource(ref.watch(appDatabaseProvider)),
    session: ref.watch(sessionReaderProvider),
  );
});

/// Selected range (spec §29). Defaults to This Month.
final statisticsRangeProvider =
    NotifierProvider<StatisticsRangeController, StatisticsRangeSelection>(
        StatisticsRangeController.new);

class StatisticsRangeController
    extends Notifier<StatisticsRangeSelection> {
  @override
  StatisticsRangeSelection build() =>
      const StatisticsRangeSelection(StatisticsRange.month);

  void setRange(StatisticsRange range) =>
      state = StatisticsRangeSelection(range);

  /// Custom bounds are normalized (from ≤ to, midnight-anchored) by the
  /// resolver — the controller just stores them.
  void setCustom(DateTime from, DateTime to) =>
      state = StatisticsRangeSelection(StatisticsRange.custom,
          customFrom: from, customTo: to);
}

/// Statistics for the selected range — re-runs on range change and on
/// login/logout. All LOCAL (works offline).
final statisticsProvider =
    FutureProvider.autoDispose<DiaryStatistics>((ref) {
  ref.watch(sessionProvider);
  final selection = ref.watch(statisticsRangeProvider);
  final (from, to) = resolveStatisticsRange(selection, DateTime.now());
  return ref
      .watch(statisticsRepositoryProvider)
      .getStatistics(dateFrom: from, dateTo: to);
});
