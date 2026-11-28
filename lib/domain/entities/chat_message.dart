import 'proposed_delete.dart';
import 'proposed_edit.dart';

/// A reference to a diary entry cited by the AI (spec §48).
class EntryReference {
  const EntryReference({
    required this.entryId,
    required this.date,
    this.title,
  });

  final String entryId;

  /// ISO 'yyyy-MM-dd' — displayed as the citation.
  final String date;
  final String? title;

  factory EntryReference.fromJson(Map<String, dynamic> json) =>
      EntryReference(
        entryId: json['id'] as String? ?? '',
        date: json['date'] as String? ?? '',
        title: json['title'] as String?,
      );

  Map<String, dynamic> toJson() =>
      {'id': entryId, 'date': date, 'title': title};
}

/// One chat message (spec §45).
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.role, // 'user' | 'assistant'
    required this.content,
    this.entryRefs = const [],
    this.proposedEdit,
    this.editStatus,
    this.proposedDelete,
    this.deleteStatus,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String role;
  final String content;

  /// Entry references (assistant messages only — spec §48).
  final List<EntryReference> entryRefs;

  /// Proposed diary edit (assistant messages only — Task 22).
  final ProposedEdit? proposedEdit;

  /// 'pending' | 'applied' | 'cancelled' | null (Task 22).
  final EditStatus? editStatus;

  /// Proposed deletion (assistant messages only — Task 23).
  final ProposedDelete? proposedDelete;

  /// 'pending' | 'trashed' | 'cancelled' | null (Task 23).
  final DeleteStatus? deleteStatus;

  final DateTime createdAt;

  bool get isUser => role == 'user';
}

/// One conversation (grouping of messages).
class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? title;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// The response from the chatbot service (returned per message).
class ChatbotResponse {
  const ChatbotResponse({
    required this.text,
    this.entryRefs = const [],
  });

  final String text;

  /// Entries that were used to generate the answer (spec §48).
  final List<EntryReference> entryRefs;
}
