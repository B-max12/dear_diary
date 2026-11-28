import 'dart:convert';

import '../../domain/entities/chat_message.dart';
import '../../domain/entities/proposed_delete.dart';
import '../../domain/entities/proposed_edit.dart';
import '../local/database/app_database.dart' as local;

abstract final class ChatMappers {
  static ChatMessage toMessageDomain(local.AiMessage row) {
    final metadata = _decodeMetadata(row.metadata);
    final refs = _parseEntryRefs(row.metadata);

    // Proposed edit (Task 22 — stored in metadata).
    ProposedEdit? proposedEdit;
    EditStatus? editStatus;
    final editJson = metadata['proposedEdit'];
    if (editJson is Map<String, dynamic>) {
      proposedEdit = ProposedEdit.fromJson(editJson);
      editStatus = _editStatusFromString(metadata['editStatus'] as String?);
    }

    // Proposed delete (Task 23 — stored in metadata).
    ProposedDelete? proposedDelete;
    DeleteStatus? deleteStatus;
    final deleteJson = metadata['proposedDelete'];
    if (deleteJson is Map<String, dynamic>) {
      proposedDelete = ProposedDelete.fromJson(deleteJson);
      deleteStatus = _deleteStatusFromString(metadata['deleteStatus'] as String?);
    }

    return ChatMessage(
      id: row.id,
      conversationId: row.conversationId,
      role: row.role,
      content: row.content,
      entryRefs: refs,
      proposedEdit: proposedEdit,
      editStatus: editStatus,
      proposedDelete: proposedDelete,
      deleteStatus: deleteStatus,
      createdAt: row.createdAt,
    );
  }

  static ChatConversation toConversationDomain(
          local.AiConversation row) =>
      ChatConversation(
        id: row.id,
        title: row.title,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  static Map<String, dynamic> messageCloudJson(local.AiMessage row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'conversation_id': row.conversationId,
        'role': row.role,
        'content': row.content,
        'metadata': _decodeMetadata(row.metadata),
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };

  static Map<String, dynamic> conversationCloudJson(
          local.AiConversation row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'title': row.title,
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };

  static List<EntryReference> _parseEntryRefs(String metadataJson) {
    try {
      final decoded = jsonDecode(metadataJson);
      if (decoded is Map<String, dynamic>) {
        final refs = decoded['entryRefs'];
        if (refs is List) {
          return refs
              .whereType<Map>()
              .map((r) => EntryReference.fromJson(
                  Map<String, dynamic>.from(r)))
              .toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  static Map<String, dynamic> _decodeMetadata(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  static EditStatus? _editStatusFromString(String? value) =>
      switch (value) {
        'applied' => EditStatus.applied,
        'cancelled' => EditStatus.cancelled,
        'pending' => EditStatus.pending,
        _ => null,
      };

  static DeleteStatus? _deleteStatusFromString(String? value) =>
      switch (value) {
        'trashed' => DeleteStatus.trashed,
        'cancelled' => DeleteStatus.cancelled,
        'pending' => DeleteStatus.pending,
        _ => null,
      };
}
