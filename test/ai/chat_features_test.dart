import 'package:dear_diary/data/local/database/app_database.dart' as local;
import 'package:dear_diary/data/local/datasources/analysis_local_data_source.dart';
import 'package:dear_diary/data/local/datasources/chat_local_data_source.dart';
import 'package:dear_diary/services/ai/chat/chat_metadata_service.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AnalysisLocalDataSource Duplicate Safety', () {
    late local.AppDatabase db;
    late AnalysisLocalDataSource dataSource;

    setUp(() {
      db = local.AppDatabase.forTesting(NativeDatabase.memory());
      dataSource = AnalysisLocalDataSource(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('getSummary returns single latest summary when multiple exist without throwing StateError', () async {
      final now = DateTime.now();
      // Insert multiple summaries for same user, type, periodStart
      await db.into(db.aiSummaries).insert(local.AiSummariesCompanion.insert(
            id: 'sum_1',
            userId: 'user_1',
            summaryType: 'weekly',
            periodStart: '2026-09-14',
            periodEnd: '2026-09-20',
            content: 'Summary 1',
            createdAt: Value(now.subtract(const Duration(minutes: 5))),
          ));

      await db.into(db.aiSummaries).insert(local.AiSummariesCompanion.insert(
            id: 'sum_2',
            userId: 'user_1',
            summaryType: 'weekly',
            periodStart: '2026-09-14',
            periodEnd: '2026-09-20',
            content: 'Summary 2 (Latest)',
            createdAt: Value(now),
          ));

      // Should NOT throw Bad state: Too many elements
      final summary = await dataSource.getSummary('user_1', 'weekly', '2026-09-14');
      expect(summary, isNotNull);
      expect(summary!.id, 'sum_2');
      expect(summary.content, 'Summary 2 (Latest)');
    });

    test('upsertSummary updates existing summary in place', () async {
      await dataSource.upsertSummary(local.AiSummariesCompanion.insert(
        id: 'sum_1',
        userId: 'user_1',
        summaryType: 'monthly',
        periodStart: '2026-09-01',
        periodEnd: '2026-09-30',
        content: 'Initial monthly',
      ));

      await dataSource.upsertSummary(local.AiSummariesCompanion.insert(
        id: 'sum_2',
        userId: 'user_1',
        summaryType: 'monthly',
        periodStart: '2026-09-01',
        periodEnd: '2026-09-30',
        content: 'Updated monthly in-place',
      ));

      final all = await db.select(db.aiSummaries).get();
      expect(all.length, 1);
      expect(all.first.content, 'Updated monthly in-place');
    });
  });

  group('ChatLocalDataSource Deletion', () {
    late local.AppDatabase db;
    late ChatLocalDataSource dataSource;

    setUp(() {
      db = local.AppDatabase.forTesting(NativeDatabase.memory());
      dataSource = ChatLocalDataSource(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('deleteConversation soft deletes conversation and its messages', () async {
      await dataSource.insertConversation(local.AiConversationsCompanion.insert(
        id: 'conv_1',
        userId: 'user_1',
        title: const Value('My Chat'),
      ));

      await dataSource.insertMessage(local.AiMessagesCompanion.insert(
        id: 'msg_1',
        userId: 'user_1',
        conversationId: 'conv_1',
        role: 'user',
        content: 'Hello AI',
      ));

      await dataSource.deleteConversation('conv_1');

      final convs = await dataSource.watchConversations('user_1').first;
      expect(convs, isEmpty);

      final msgs = await dataSource.watchMessages('conv_1').first;
      expect(msgs, isEmpty);
    });

    test('deleteMessage soft deletes individual message', () async {
      await dataSource.insertMessage(local.AiMessagesCompanion.insert(
        id: 'msg_to_delete',
        userId: 'user_1',
        conversationId: 'conv_1',
        role: 'user',
        content: 'Delete me',
      ));

      await dataSource.deleteMessage('msg_to_delete');

      final msgs = await dataSource.watchMessages('conv_1').first;
      expect(msgs, isEmpty);
    });
  });

  group('ChatMetadataService', () {
    test('toggles star and lock correctly', () async {
      SharedPreferences.setMockInitialValues({});
      const service = ChatMetadataService();

      expect(await service.getStarredIds(), isEmpty);
      final isStarred = await service.toggleStar('conv_1');
      expect(isStarred, isTrue);
      expect(await service.getStarredIds(), {'conv_1'});

      final unstarred = await service.toggleStar('conv_1');
      expect(unstarred, isFalse);
      expect(await service.getStarredIds(), isEmpty);

      final isLocked = await service.toggleLock('conv_1');
      expect(isLocked, isTrue);
      expect(await service.getLockedIds(), {'conv_1'});
    });
  });
}
