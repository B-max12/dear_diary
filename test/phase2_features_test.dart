import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/time_capsule.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/entities/mood.dart';
import 'package:dear_diary/services/ai/prompts/writing_coach_service.dart';
import 'package:dear_diary/services/dreams/dream_journal_service.dart';
import 'package:dear_diary/services/ai/analysis/voice_journal_transformer.dart';

void main() {
  group('Phase 2: Time Capsule Tests', () {
    test('TimeCapsule unlock status and countdown calculation', () {
      final now = DateTime.now();

      final lockedCapsule = TimeCapsule(
        id: 'tc-locked',
        userId: 'user-test',
        title: 'Letter to my 2030 self',
        content: 'I hope you are happy and thriving.',
        createdAt: now.subtract(const Duration(days: 10)),
        unlockDate: now.add(const Duration(days: 30)),
        recipient: 'Future Me',
      );

      expect(lockedCapsule.isUnlockable, isFalse);
      expect(lockedCapsule.timeRemaining.inDays, greaterThanOrEqualTo(29));

      final unlockedCapsule = TimeCapsule(
        id: 'tc-unlocked',
        userId: 'user-test',
        title: 'Open Today',
        content: 'Surprise!',
        createdAt: now.subtract(const Duration(days: 365)),
        unlockDate: now.subtract(const Duration(hours: 1)),
        recipient: 'Future Me',
      );

      expect(unlockedCapsule.isUnlockable, isTrue);
      expect(unlockedCapsule.timeRemaining, equals(Duration.zero));
    });

    test('TimeCapsule JSON serialization / deserialization roundtrip', () {
      final capsule = TimeCapsule(
        id: 'test-123',
        userId: 'user-test',
        title: 'Golden Memory',
        content: 'We walked by the river at dawn.',
        createdAt: DateTime(2026, 1, 1),
        unlockDate: DateTime(2027, 1, 1),
        recipient: 'Awab',
        isOpened: false,
        sealColor: 0xFFB45309,
        sealInitial: 'A',
      );

      final json = capsule.toJson();
      final revived = TimeCapsule.fromJson(json);

      expect(revived.id, equals(capsule.id));
      expect(revived.userId, equals(capsule.userId));
      expect(revived.title, equals(capsule.title));
      expect(revived.content, equals(capsule.content));
      expect(revived.recipient, equals(capsule.recipient));
      expect(revived.sealColor, equals(capsule.sealColor));
      expect(revived.sealInitial, equals(capsule.sealInitial));
    });
  });

  group('Phase 2: Writing Coach & Smart Prompts Tests', () {
    test('WritingCoachService generates relevant prompts according to time and mood', () {
      // Morning prompts (8:30 AM)
      final morningPrompts = WritingCoachService.getPrompts(
        now: DateTime(2026, 5, 1, 8, 30),
      );
      expect(morningPrompts, isNotEmpty);
      expect(
        morningPrompts.any((p) => p.category == 'Morning Intention' || p.category == 'Morning Gratitude'),
        isTrue,
      );

      // Evening prompts with Sad mood continuity
      const sadMood = Mood(
        id: 'mood-sad',
        userId: 'user-test',
        name: 'Sad',
        icon: '😢',
      );
      final sadEntry = DiaryEntry(
        id: 'entry-1',
        userId: 'user-test',
        title: 'Tough day',
        content: 'Hard moments today.',
        entryDate: DateTime(2026, 5, 1),
        createdAt: DateTime(2026, 5, 1, 20),
        updatedAt: DateTime(2026, 5, 1, 20),
        moodId: 'mood-sad',
      );

      final eveningSadPrompts = WritingCoachService.getPrompts(
        now: DateTime(2026, 5, 1, 22, 15),
        recentEntries: [sadEntry],
        moodLookup: {'mood-sad': sadMood},
      );
      expect(eveningSadPrompts, isNotEmpty);
      expect(
        eveningSadPrompts.any((p) => p.category == 'Gentle Care'),
        isTrue,
      );

      // Deep inquiry prompts are always included
      expect(
        eveningSadPrompts.any((p) => p.category == 'Time Travel' || p.category == 'Sanctuary'),
        isTrue,
      );
    });
  });

  group('Phase 2: Dream Journal Tests', () {
    test('DreamJournalService contains archetypes dictionary', () {
      final symbols = DreamJournalService.defaultSymbols;
      expect(symbols, isNotEmpty);
      expect(symbols.any((s) => s.name.toLowerCase().contains('flying')), isTrue);
      expect(symbols.any((s) => s.name.toLowerCase().contains('water')), isTrue);
      expect(symbols.any((s) => s.name.toLowerCase().contains('falling')), isTrue);
    });
  });

  group('Phase 2: Voice Journal Transformer Tests', () {
    test('Heuristic fallback formats stream of consciousness thoughts into diary entry', () async {
      const transformer = VoiceJournalTransformer(null);
      const rawSpeech =
          'Today was pretty crazy at the office. We shipped the major release and the client loved it. '
          'I felt so relieved and grateful for the team. Afterwards we had coffee and celebrated.';

      final structured = await transformer.transform(
        rawTranscript: rawSpeech,
        date: DateTime.now(),
      );

      expect(structured.title, isNotEmpty);
      expect(structured.content, isNotEmpty);
      expect(structured.content, contains('Today was pretty crazy'));
      expect(structured.detectedMood, isNotEmpty);
      expect(structured.takeaways, isNotEmpty);
    });
  });
}
