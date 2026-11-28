import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../domain/entities/entry_block.dart' as domain;
import '../local/database/app_database.dart' as local;

/// Three-way mapper for entry blocks:
///   Drift row ↔ domain entity ↔ cloud JSON.
abstract final class EntryBlockMapper {
  /// Drift row → domain entity.
  static domain.EntryBlock toDomain(local.EntryBlock row) => domain.EntryBlock(
        id: row.id,
        userId: row.userId,
        entryId: row.entryId,
        blockType: row.blockType,
        position: row.position,
        content: row.content,
        metadata: _parseMetadata(row.metadata),
      );

  /// Domain entity → Drift companion (for inserts).
  static local.EntryBlocksCompanion toCompanion(
    domain.EntryBlock block, {
    required String syncStatus,
  }) =>
      local.EntryBlocksCompanion(
        id: Value(block.id),
        userId: Value(block.userId),
        entryId: Value(block.entryId),
        blockType: Value(block.blockType),
        position: Value(block.position),
        content: Value(block.content),
        metadata: Value(jsonEncode(block.metadata)),
        createdAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        syncStatus: Value(syncStatus),
      );

  /// Drift row → cloud JSON (snake_case, ISO-8601 UTC).
  static Map<String, dynamic> toCloudJson(local.EntryBlock row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'entry_id': row.entryId,
        'block_type': row.blockType,
        'position': row.position,
        'content': row.content,
        'metadata': _parseMetadata(row.metadata),
        'created_at': _iso(row.createdAt),
        'updated_at': _iso(row.updatedAt),
        'deleted_at': row.deletedAt == null ? null : _iso(row.deletedAt!),
      };

  /// Cloud JSON → Drift companion (future pull sync).
  static local.EntryBlocksCompanion fromCloudJson(
          Map<String, dynamic> json) =>
      local.EntryBlocksCompanion(
        id: Value(json['id'] as String),
        userId: Value(json['user_id'] as String),
        entryId: Value(json['entry_id'] as String),
        blockType: Value(json['block_type'] as String),
        position: Value((json['position'] as num?)?.toInt() ?? 0),
        content: Value(json['content'] as String?),
        metadata: Value((json['metadata'] as String?) ?? '{}'),
        createdAt: Value(DateTime.parse(json['created_at'] as String)),
        updatedAt: Value(DateTime.parse(json['updated_at'] as String)),
        deletedAt: Value(json['deleted_at'] == null
            ? null
            : DateTime.parse(json['deleted_at'] as String)),
        syncStatus: const Value(AppConstants.syncStatusSynced),
      );

  static Map<String, dynamic> _parseMetadata(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      return const <String, dynamic>{};
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  static String _iso(DateTime dt) => dt.toUtc().toIso8601String();
}
