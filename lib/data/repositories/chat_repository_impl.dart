import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/session_reader.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/proposed_delete.dart';
import '../../domain/entities/proposed_edit.dart';
import '../../domain/repositories/chat_repository.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/chat_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'chat_mappers.dart';

class ChatRepositoryImpl implements ChatRepository, SyncPusher {
  ChatRepositoryImpl({
    required ChatLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger;

  final ChatLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;

  // ── Conversations ─────────────────────────────────────────────

  @override
  Future<String> createConversation({String? title}) async {
    final userId = _requireUserId();
    final id = AppUuid.generate();
    final now = DateTime.now();

    await _local.insertConversation(
      local.AiConversationsCompanion.insert(
        id: id,
        userId: userId,
        title: Value(title),
        createdAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();
    return id;
  }

  @override
  Future<void> updateTitle(String conversationId, String title) async {
    final now = DateTime.now();
    await _local.updateConversation(
      conversationId,
      local.AiConversationsCompanion(
        title: Value(title),
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );
    _trigger.scheduleSync();
  }

  @override
  Future<ChatConversation?> getLatestConversation() async {
    final userId = _session.currentUserId;
    if (userId == null) return null;
    final row = await _local.getLatestConversation(userId);
    if (row == null) return null;
    return ChatMappers.toConversationDomain(row);
  }

  @override
  Stream<List<ChatConversation>> watchConversations() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchConversations(userId)
        .map((rows) => rows.map(ChatMappers.toConversationDomain).toList());
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    await _local.deleteConversation(conversationId);
    _trigger.scheduleSync();
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    await _local.deleteMessage(messageId);
    _trigger.scheduleSync();
  }

  // ── Messages ──────────────────────────────────────────────────

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    return _local
        .watchMessages(conversationId)
        .map((rows) => rows.map(ChatMappers.toMessageDomain).toList());
  }

  @override
  Future<String> addMessage({
    required String conversationId,
    required String role,
    required String content,
    List<EntryReference> entryRefs = const [],
    ProposedEdit? proposedEdit,
    ProposedDelete? proposedDelete,
  }) async {
    final userId = _requireUserId();
    final id = AppUuid.generate();
    final now = DateTime.now();

    final metadataMap = <String, dynamic>{};
    if (entryRefs.isNotEmpty) {
      metadataMap['entryRefs'] = [
        for (final ref in entryRefs) ref.toJson()
      ];
    }
    if (proposedEdit != null) {
      metadataMap['proposedEdit'] = proposedEdit.toJson();
      metadataMap['editStatus'] = 'pending';
    }
    if (proposedDelete != null) {
      metadataMap['proposedDelete'] = proposedDelete.toJson();
      metadataMap['deleteStatus'] = 'pending';
    }

    final metadata =
        metadataMap.isEmpty ? '{}' : jsonEncode(metadataMap);

    await _local.insertMessage(local.AiMessagesCompanion.insert(
      id: id,
      userId: userId,
      conversationId: conversationId,
      role: role,
      content: content,
      metadata: Value(metadata),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    // Touch the conversation's updatedAt.
    await _local.updateConversation(
      conversationId,
      local.AiConversationsCompanion(
        updatedAt: Value(now),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();
    return id;
  }

  @override
  Future<void> updateMessageMetadata(
      String messageId, Map<String, dynamic> metadata) async {
    await _local.updateMessageMetadata(messageId, jsonEncode(metadata));
    _trigger.scheduleSync();
  }

  // ── Sync (SyncPusher): conversations BEFORE messages (FK) ────

  @override
  Future<void> sync() => _trigger.syncNow();

  @override
  Future<int> pushPending() async {
    final userId = _session.currentUserId;
    if (userId == null) return 0;
    var pushed = 0;

    final conversations = await _local.pendingConversations(userId);
    if (conversations.isNotEmpty) {
      await _cloud.upsert(
        'ai_conversations',
        conversations
            .map(ChatMappers.conversationCloudJson)
            .toList(),
      );
      await _local.markConversationsSynced(
          conversations.map((c) => c.id).toList());
      pushed += conversations.length;
    }

    final messages = await _local.pendingMessages(userId);
    if (messages.isNotEmpty) {
      await _cloud.upsert(
        'ai_messages',
        messages.map(ChatMappers.messageCloudJson).toList(),
      );
      await _local.markMessagesSynced(
          messages.map((m) => m.id).toList());
      pushed += messages.length;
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
