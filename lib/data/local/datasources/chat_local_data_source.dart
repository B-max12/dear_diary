import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../database/app_database.dart' as local;

/// Drift data source for ai_conversations + ai_messages.
class ChatLocalDataSource {
  ChatLocalDataSource(this._db);

  final local.AppDatabase _db;

  // ── Conversations ─────────────────────────────────────────────

  Future<void> insertConversation(
          local.AiConversationsCompanion row) =>
      _db.into(_db.aiConversations).insert(row);

  Future<void> updateConversation(
          String id, local.AiConversationsCompanion patch) =>
      (_db.update(_db.aiConversations)..where((t) => t.id.equals(id)))
          .write(patch);

  Future<local.AiConversation?> getLatestConversation(String userId) =>
      (_db.select(_db.aiConversations)
            ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
            ..limit(1))
          .getSingleOrNull();

  Stream<List<local.AiConversation>> watchConversations(String userId) =>
      (_db.select(_db.aiConversations)
            ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
          .watch();

  Future<void> deleteConversation(String id) async {
    final now = DateTime.now();
    await (_db.update(_db.aiConversations)..where((t) => t.id.equals(id))).write(
      local.AiConversationsCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );
    await (_db.update(_db.aiMessages)
          ..where((t) => t.conversationId.equals(id) & t.deletedAt.isNull()))
        .write(
      local.AiMessagesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );
  }

  // ── Messages ──────────────────────────────────────────────────

  Future<void> insertMessage(local.AiMessagesCompanion row) =>
      _db.into(_db.aiMessages).insert(row);

  Future<void> deleteMessage(String id) async {
    final now = DateTime.now();
    await (_db.update(_db.aiMessages)..where((t) => t.id.equals(id))).write(
      local.AiMessagesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );
  }

  Stream<List<local.AiMessage>> watchMessages(
          String conversationId) =>
      (_db.select(_db.aiMessages)
            ..where((t) =>
                t.conversationId.equals(conversationId) &
                t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  Future<List<local.AiMessage>> pendingMessages(String userId) =>
      (_db.select(_db.aiMessages)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ])))
          .get();

  Future<List<local.AiConversation>> pendingConversations(
          String userId) =>
      (_db.select(_db.aiConversations)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ])))
          .get();

  Future<void> markMessagesSynced(List<String> ids) =>
      (_db.update(_db.aiMessages)..where((t) => t.id.isIn(ids))).write(
        const local.AiMessagesCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  Future<void> markConversationsSynced(List<String> ids) =>
      (_db.update(_db.aiConversations)
              ..where((t) => t.id.isIn(ids)))
          .write(
        const local.AiConversationsCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  Future<void> updateMessageMetadata(String messageId, String metadataJson) =>
      (_db.update(_db.aiMessages)..where((t) => t.id.equals(messageId)))
          .write(local.AiMessagesCompanion(
        metadata: Value(metadataJson),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ));
}
