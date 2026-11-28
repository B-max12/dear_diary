import '../../core/utils/date_iso.dart';
import '../../domain/entities/daily_reflection.dart';
import '../local/database/app_database.dart' as local;

abstract final class ReflectionMappers {
  static DailyReflection toDailyDomain(local.DailyReflection row) {
    return DailyReflection(
      id: row.id,
      userId: row.userId,
      date: DateIso.parse(row.reflectionDate),
      type: row.reflectionType,
      contentId: row.contentId,
      response: row.response,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  static QuranReflection toQuranDomain(local.QuranReflection row) {
    return QuranReflection(
      id: row.id,
      userId: row.userId,
      date: DateIso.parse(row.reflectionDate),
      verseId: row.verseId,
      response: row.response,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  static Map<String, dynamic> toDailyCloudJson(local.DailyReflection row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'reflection_date': row.reflectionDate,
        'reflection_type': row.reflectionType,
        'content_id': row.contentId,
        'response': row.response,
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };

  static Map<String, dynamic> toQuranCloudJson(local.QuranReflection row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'reflection_date': row.reflectionDate,
        'verse_id': row.verseId,
        'response': row.response,
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };
}
