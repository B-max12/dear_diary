import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/chat_message.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/entities/diary_statistics.dart';
import 'package:dear_diary/domain/entities/proposed_delete.dart';
import 'package:dear_diary/domain/entities/proposed_edit.dart';
import 'package:dear_diary/domain/repositories/chat_repository.dart';
import 'package:dear_diary/domain/repositories/statistics_repository.dart';
import 'package:dear_diary/services/ai/chat/chatbot_service.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';
import 'package:dear_diary/services/ai/search/embedding_service.dart';
import 'package:dear_diary/services/ai/tools/delete_tools_service.dart';
import 'package:dear_diary/services/ai/tools/edit_tools_service.dart';
import 'fake_diary_repository.dart';

class FakeChatRepository implements ChatRepository {
  final List<ChatMessage> messages = [];

  @override
  Future<String> createConversation({String? title}) async => 'conv_1';

  @override
  Future<void> updateTitle(String conversationId, String title) async {}

  @override
  Future<ChatConversation?> getLatestConversation() async => null;

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) =>
      Stream.value(messages);

  @override
  Future<String> addMessage({
    required String conversationId,
    required String role,
    required String content,
    List<EntryReference> entryRefs = const [],
    ProposedEdit? proposedEdit,
    ProposedDelete? proposedDelete,
  }) async {
    final msg = ChatMessage(
      id: 'msg_${messages.length + 1}',
      conversationId: conversationId,
      role: role,
      content: content,
      entryRefs: entryRefs,
      proposedEdit: proposedEdit,
      proposedDelete: proposedDelete,
      createdAt: DateTime.now(),
    );
    messages.add(msg);
    return msg.id;
  }

  @override
  Future<void> updateMessageMetadata(
      String messageId, Map<String, dynamic> metadata) async {}

  @override
  Stream<List<ChatConversation>> watchConversations() => Stream.value(const []);

  @override
  Future<void> deleteConversation(String conversationId) async {}

  @override
  Future<void> deleteMessage(String messageId) async {
    messages.removeWhere((m) => m.id == messageId);
  }

  @override
  Future<void> sync() async {}
}

class FakeStatisticsRepository implements StatisticsRepository {
  @override
  Future<DiaryStatistics> getStatistics(
      {DateTime? dateFrom, DateTime? dateTo}) async {
    return const DiaryStatistics(
      totalEntries: 12,
      totalWords: 3400,
      averageWords: 283.3,
      currentStreak: 5,
      longestStreak: 14,
      totalPhotos: 3,
      totalAudios: 1,
    );
  }
}

class FakeEmbeddingService extends EmbeddingService {
  FakeEmbeddingService()
      : super(
          aiService: AIService(primary: MockProvider()),
          local: null,
          currentUserId: () => 'u1',
        );

  @override
  bool get isReady => false;
}

void main() {
  group('ChatbotService Tests', () {
    late FakeDiaryRepository diaryRepo;
    late FakeChatRepository chatRepo;
    late FakeStatisticsRepository statsRepo;
    late MockProvider mockProvider;
    late AIService aiService;
    late ChatbotService chatbot;

    setUp(() {
      diaryRepo = FakeDiaryRepository();
      chatRepo = FakeChatRepository();
      statsRepo = FakeStatisticsRepository();
      mockProvider = MockProvider();
      aiService = AIService(primary: mockProvider);

      chatbot = ChatbotService(
        aiService: aiService,
        diaryRepository: diaryRepo,
        embeddingService: FakeEmbeddingService(),
        chatRepository: chatRepo,
        statisticsRepository: statsRepo,
        editTools: EditToolsService(aiService: aiService, diaryRepository: diaryRepo),
        deleteTools: DeleteToolsService(diaryRepository: diaryRepo),
      );
    });

    test('sendMessage answers question and stores both user and assistant messages', () async {
      final entry = DiaryEntry(
        id: 'e1',
        userId: 'u1',
        entryDate: DateTime(2026, 9, 5),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'Gardening Morning',
        content: 'I planted tomatoes and basil in the backyard today.',
      );
      diaryRepo.seed([entry]);

      final res = await chatbot.sendMessage(
        conversationId: 'conv_1',
        userMessage: 'What did I plant in the backyard?',
      );

      expect(res.text, isNotEmpty);
      expect(chatRepo.messages.length, equals(2));
      expect(chatRepo.messages[0].role, equals('user'));
      expect(chatRepo.messages[1].role, equals('assistant'));
    });

    test('routes statistics intent to statistics summary', () async {
      final res = await chatbot.sendMessage(
        conversationId: 'conv_1',
        userMessage: 'What are my total entry stats and current streak?',
      );

      expect(res.text, contains('Total entries: 12'));
      expect(res.text, contains('Current streak: 5'));
      expect(chatRepo.messages.length, equals(2));
    });

    test('proposes deletion card for delete intent', () async {
      final entry = DiaryEntry(
        id: 'del_1',
        userId: 'u1',
        entryDate: DateTime(2026, 9, 5),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'Discardable Draft',
        content: 'Trash me please',
      );
      diaryRepo.seed([entry]);

      await chatbot.sendMessage(
        conversationId: 'conv_1',
        userMessage: 'Delete my entry from 2026-09-05',
      );

      expect(chatRepo.messages.length, equals(2));
      final assistantMsg = chatRepo.messages.last;
      expect(assistantMsg.proposedDelete, isNotNull);
      expect(assistantMsg.proposedDelete!.entryId, equals('del_1'));
    });
  });
}
