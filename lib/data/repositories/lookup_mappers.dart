import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/mood.dart';
import '../local/database/app_database.dart' as local;

/// Drift row ↔ domain entity ↔ cloud JSON for categories & moods.
abstract final class LookupMappers {
  static Category toCategory(local.Category row) => Category(
        id: row.id,
        userId: row.userId,
        name: row.name,
        icon: row.icon,
        color: row.color,
        isDefault: row.isDefault,
      );

  static Mood toMood(local.Mood row) => Mood(
        id: row.id,
        userId: row.userId,
        name: row.name,
        icon: row.icon,
        isDefault: row.isDefault,
      );

  static Map<String, dynamic> categoryCloudJson(local.Category row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'name': row.name,
        'icon': row.icon,
        'color': row.color,
        'is_default': row.isDefault,
        'sort_order': row.sortOrder,
        'created_at': _iso(row.createdAt),
        'updated_at': _iso(row.updatedAt),
        'deleted_at': row.deletedAt == null ? null : _iso(row.deletedAt!),
      };

  static Map<String, dynamic> moodCloudJson(local.Mood row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'name': row.name,
        'icon': row.icon,
        'score': 3,
        'is_default': row.isDefault,
        'sort_order': row.sortOrder,
        'created_at': _iso(row.createdAt),
        'updated_at': _iso(row.updatedAt),
        'deleted_at': row.deletedAt == null ? null : _iso(row.deletedAt!),
      };

  static local.CategoriesCompanion categoryFromCloudJson(
          Map<String, dynamic> json) =>
      local.CategoriesCompanion(
        id: Value(json['id'] as String),
        userId: Value(json['user_id'] as String),
        name: Value(json['name'] as String),
        icon: Value(json['icon'] as String?),
        color: Value(json['color'] as String?),
        isDefault: Value((json['is_default'] as bool?) ?? false),
        sortOrder: Value((json['sort_order'] as num?)?.toInt() ?? 0),
        createdAt: Value(DateTime.parse(json['created_at'] as String)),
        updatedAt: Value(DateTime.parse(json['updated_at'] as String)),
        deletedAt: Value(json['deleted_at'] == null
            ? null
            : DateTime.parse(json['deleted_at'] as String)),
        syncStatus: const Value(AppConstants.syncStatusSynced),
      );

  static local.MoodsCompanion moodFromCloudJson(
          Map<String, dynamic> json) =>
      local.MoodsCompanion(
        id: Value(json['id'] as String),
        userId: Value(json['user_id'] as String),
        name: Value(json['name'] as String),
        icon: Value(json['icon'] as String),
        isDefault: Value((json['is_default'] as bool?) ?? false),
        sortOrder: Value((json['sort_order'] as num?)?.toInt() ?? 0),
        createdAt: Value(DateTime.parse(json['created_at'] as String)),
        updatedAt: Value(DateTime.parse(json['updated_at'] as String)),
        deletedAt: Value(json['deleted_at'] == null
            ? null
            : DateTime.parse(json['deleted_at'] as String)),
        syncStatus: const Value(AppConstants.syncStatusSynced),
      );

  static String _iso(DateTime dt) => dt.toUtc().toIso8601String();
}
