import '../entities/chat_message.dart';
import '../entities/proposed_delete.dart';
import '../entities/proposed_edit.dart';

/// Contract for chat persistence (spec Task 21).
abstract interface class ChatRepository {
  /// Creates a new conversation; returns its ID.
  Future<String> createConversation({String? title});

  /// Updates the conversation title (e.g., from the first message).
  Future<void> updateTitle(String conversationId, String title);

  /// The most recent conversation, or null.
  Future<ChatConversation?> getLatestConversation();

  /// All messages in a conversation, oldest first.
  Stream<List<ChatMessage>> watchMessages(String conversationId);

  /// Stores a message; returns its ID.
  Future<String> addMessage({
    required String conversationId,
    required String role, // 'user' | 'assistant'
    required String content,
    List<EntryReference> entryRefs = const [],
    ProposedEdit? proposedEdit,
    ProposedDelete? proposedDelete,
  });

  /// Updates a message's metadata (e.g., edit status — Task 22, delete status — Task 23).
  Future<void> updateMessageMetadata(
      String messageId, Map<String, dynamic> metadata);

  /// All non-deleted conversations, most recently updated first.
  Stream<List<ChatConversation>> watchConversations();

  /// Soft-deletes a conversation and its messages.
  Future<void> deleteConversation(String conversationId);

  /// Soft-deletes a single message.
  Future<void> deleteMessage(String messageId);

  Future<void> sync();
}
