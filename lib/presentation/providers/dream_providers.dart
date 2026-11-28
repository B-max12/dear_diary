import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dream_entry.dart';
import '../../services/ai/analysis/dream_interpreter.dart';
import '../../services/dreams/dream_journal_service.dart';
import 'ai_providers.dart';
import 'diary_providers.dart' show sessionReaderProvider;

final dreamJournalServiceProvider = Provider<DreamJournalService>((ref) {
  return DreamJournalService.instance;
});

class DreamEntriesNotifier extends AsyncNotifier<List<DreamEntry>> {
  @override
  Future<List<DreamEntry>> build() async {
    final userId = ref.watch(sessionReaderProvider).currentUserId ?? 'local_user';
    return ref.watch(dreamJournalServiceProvider).loadDreams(userId);
  }

  Future<DreamEntry> saveDream({
    String? id,
    required DateTime date,
    required String title,
    required String content,
    bool isLucid = false,
    int sleepQuality = 3,
    int clarityRating = 3,
    List<String> symbols = const [],
    String? aiInterpretation,
  }) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    final dream = await ref.read(dreamJournalServiceProvider).saveDream(
          id: id,
          userId: userId,
          date: date,
          title: title,
          content: content,
          isLucid: isLucid,
          sleepQuality: sleepQuality,
          clarityRating: clarityRating,
          symbols: symbols,
          aiInterpretation: aiInterpretation,
        );
    ref.invalidateSelf();
    return dream;
  }

  Future<void> deleteDream(String id) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    await ref.read(dreamJournalServiceProvider).deleteDream(id, userId);
    ref.invalidateSelf();
  }
}

final dreamEntriesProvider =
    AsyncNotifierProvider<DreamEntriesNotifier, List<DreamEntry>>(
  DreamEntriesNotifier.new,
);

final dreamInterpreterProvider = Provider<DreamInterpreter>((ref) {
  dynamic aiService;
  try {
    aiService = ref.watch(aiServiceProvider).value;
  } catch (_) {
    aiService = null;
  }
  return DreamInterpreter(aiService);
});
