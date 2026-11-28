import '../../core/utils/date_iso.dart';
import '../../core/utils/session_reader.dart';
import '../../domain/entities/diary_statistics.dart';
import '../../domain/repositories/statistics_repository.dart';
import '../../domain/services/statistics_calculator.dart';
import '../local/datasources/diary_local_data_source.dart';
import '../local/datasources/media_local_data_source.dart';
import '../repositories/diary_entry_mapper.dart';

class StatisticsRepositoryImpl implements StatisticsRepository {
  StatisticsRepositoryImpl({
    required DiaryLocalDataSource diaryLocal,
    required MediaLocalDataSource mediaLocal,
    required SessionReader session,
  })  : _diaryLocal = diaryLocal,
        _mediaLocal = mediaLocal,
        _session = session;

  final DiaryLocalDataSource _diaryLocal;
  final MediaLocalDataSource _mediaLocal;
  final SessionReader _session;

  @override
  Future<DiaryStatistics> getStatistics({
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final userId = _session.currentUserId;
    if (userId == null) {
      return StatisticsCalculator.calculate(entries: const []);
    }

    final isoFrom = dateFrom == null ? null : DateIso.format(dateFrom);
    final isoTo = dateTo == null ? null : DateIso.format(dateTo);

    final rows = await _diaryLocal.getBetween(userId, isoFrom, isoTo);
    final entries = rows.map(DiaryEntryMapper.toDomain).toList();

    final photos =
        await _mediaLocal.countByType(userId, 'photo', dateFrom, dateTo);
    final audios =
        await _mediaLocal.countByType(userId, 'audio', dateFrom, dateTo);

    return StatisticsCalculator.calculate(
      entries: entries,
      totalPhotos: photos,
      totalAudios: audios,
    );
  }
}
