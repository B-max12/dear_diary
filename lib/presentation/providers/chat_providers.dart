import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/chat_local_data_source.dart';
import '../../data/repositories/chat_repository_impl.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../services/ai/chat/chat_metadata_service.dart';
import '../../services/ai/chat/chatbot_service.dart';
import '../../services/ai/tools/delete_tools_service.dart';
import '../../services/ai/tools/edit_tools_service.dart';
import 'ai_providers.dart';
import 'analysis_providers.dart';
import 'app_providers.dart';
import 'diary_providers.dart';
import 'embedding_providers.dart';
import 'statistics_providers.dart';
import 'sync_providers.dart';

/// Chat repository — registered with the sync engine.
final Provider<ChatRepository> chatRepositoryProvider =
    Provider<ChatRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);
  ref.watch(analysisRepositoryProvider); // ordering: after analysis

  final repository = ChatRepositoryImpl(
    local: ChatLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
  );

  engine.register(repository);
  return repository;
});

/// AI Edit Tools service (Task 22).
final FutureProvider<EditToolsService> editToolsServiceProvider =
    FutureProvider<EditToolsService>((ref) async {
  final aiService = await ref.watch(aiServiceProvider.future);
  return EditToolsService(
    aiService: aiService,
    diaryRepository: ref.watch(diaryRepositoryProvider),
  );
});

/// AI Delete Tools service (Task 23).
final Provider<DeleteToolsService> deleteToolsServiceProvider =
    Provider<DeleteToolsService>((ref) {
  return DeleteToolsService(
    diaryRepository: ref.watch(diaryRepositoryProvider),
  );
});

/// The chatbot service.
final FutureProvider<ChatbotService> chatbotServiceProvider =
    FutureProvider<ChatbotService>((ref) async {
  final aiService = await ref.watch(aiServiceProvider.future);
  final embeddingService = await ref.watch(embeddingServiceProvider.future);
  return ChatbotService(
    aiService: aiService,
    diaryRepository: ref.watch(diaryRepositoryProvider),
    embeddingService: embeddingService,
    chatRepository: ref.watch(chatRepositoryProvider),
    statisticsRepository: ref.watch(statisticsRepositoryProvider),
    editTools: await ref.watch(editToolsServiceProvider.future),
    deleteTools: ref.watch(deleteToolsServiceProvider),
  );
});

/// The active conversation ID (null = no conversation yet).
final activeConversationIdProvider =
    NotifierProvider<ActiveConversationIdController, String?>(
        ActiveConversationIdController.new);

class ActiveConversationIdController extends Notifier<String?> {
  @override
  String? build() => null;

  @override
  set state(String? value) => super.state = value;
}

/// Messages in the active conversation (live stream).
/// Emits an immediate empty list when no conversation is active so the UI
/// renders Safina's landing actions on frame 1 instead of hanging on a spinner.
final chatMessagesProvider =
    StreamProvider.autoDispose<List<ChatMessage>>((ref) {
  final conversationId = ref.watch(activeConversationIdProvider);
  if (conversationId == null) return Stream.value(const <ChatMessage>[]);
  return ref.watch(chatRepositoryProvider).watchMessages(conversationId);
});

/// Whether the chatbot is currently generating a response.
final chatIsGeneratingProvider =
    NotifierProvider<ChatIsGeneratingController, bool>(
        ChatIsGeneratingController.new);

class ChatIsGeneratingController extends Notifier<bool> {
  @override
  bool build() => false;

  @override
  set state(bool value) => super.state = value;
}

/// All conversations (live stream from local DB).
final chatConversationsProvider =
    StreamProvider.autoDispose<List<ChatConversation>>((ref) {
  return ref.watch(chatRepositoryProvider).watchConversations();
});

/// The metadata service instance.
final chatMetadataServiceProvider =
    Provider<ChatMetadataService>((ref) => const ChatMetadataService());

/// Starred conversation IDs.
final starredChatIdsProvider =
    NotifierProvider<StarredChatIdsController, Set<String>>(
        StarredChatIdsController.new);

class StarredChatIdsController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    _load();
    return {};
  }

  Future<void> _load() async {
    final ids = await ref.read(chatMetadataServiceProvider).getStarredIds();
    state = ids;
  }

  Future<void> toggleStar(String conversationId) async {
    await ref.read(chatMetadataServiceProvider).toggleStar(conversationId);
    await _load();
  }
}

/// Locked conversation IDs.
final lockedChatIdsProvider =
    NotifierProvider<LockedChatIdsController, Set<String>>(
        LockedChatIdsController.new);

class LockedChatIdsController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    _load();
    return {};
  }

  Future<void> _load() async {
    final ids = await ref.read(chatMetadataServiceProvider).getLockedIds();
    state = ids;
  }

  Future<void> toggleLock(String conversationId) async {
    await ref.read(chatMetadataServiceProvider).toggleLock(conversationId);
    await _load();
  }
}

/// Unlocked conversations in the current session (transient in-memory).
final unlockedChatIdsProvider =
    NotifierProvider<UnlockedChatIdsController, Set<String>>(
        UnlockedChatIdsController.new);

class UnlockedChatIdsController extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  void unlock(String conversationId) {
    state = {...state, conversationId};
  }

  void lock(String conversationId) {
    state = state.where((id) => id != conversationId).toSet();
  }
}

/// Whether the Chat History sidebar is currently visible.
final chatHistorySidebarOpenProvider =
    NotifierProvider<ChatHistorySidebarOpenController, bool>(
        ChatHistorySidebarOpenController.new);

class ChatHistorySidebarOpenController extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
  void setOpen(bool open) => state = open;
}