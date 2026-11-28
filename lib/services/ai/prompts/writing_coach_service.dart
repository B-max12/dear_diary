import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';

class SmartPrompt {
  const SmartPrompt({
    required this.text,
    required this.category,
    required this.icon,
  });

  final String text;
  final String category;
  final String icon;
}

class WritingCoachService {
  static List<SmartPrompt> getPrompts({
    required DateTime now,
    List<DiaryEntry> recentEntries = const [],
    Map<String, Mood> moodLookup = const {},
  }) {
    final list = <SmartPrompt>[];

    // 1. Time of Day Context
    if (now.hour < 12) {
      list.add(const SmartPrompt(
        text: 'What intention or energy do you want to embody throughout today?',
        category: 'Morning Intention',
        icon: '🌅',
      ));
      list.add(const SmartPrompt(
        text: 'What is one quiet blessing you woke up grateful for this morning?',
        category: 'Morning Gratitude',
        icon: '☕',
      ));
    } else if (now.hour < 18) {
      list.add(const SmartPrompt(
        text: 'Pause and take a breath. What has demanded the most of your energy so far today?',
        category: 'Midday Reset',
        icon: '☀️',
      ));
      list.add(const SmartPrompt(
        text: 'What was a small victory or pleasant encounter from your afternoon?',
        category: 'Daily Wins',
        icon: '🌿',
      ));
    } else {
      list.add(const SmartPrompt(
        text: 'What emotional weight can you gently set down before sleep tonight?',
        category: 'Evening Release',
        icon: '🌙',
      ));
      list.add(const SmartPrompt(
        text: 'Looking back on today, what moment made you feel most alive or connected?',
        category: 'Night Reflection',
        icon: '✨',
      ));
    }

    // 2. Emotional Continuity
    if (recentEntries.isNotEmpty) {
      final latest = recentEntries.first;
      if (latest.moodId != null && moodLookup.containsKey(latest.moodId)) {
        final mood = moodLookup[latest.moodId]!;
        final name = mood.name.toLowerCase();

        if (name.contains('anxious') || name.contains('sad') || name.contains('angry')) {
          list.add(SmartPrompt(
            text: 'Your recent reflections carried heavy weather. What is offering you comfort or safety right now?',
            category: 'Gentle Care',
            icon: '🕊️',
          ));
        } else if (name.contains('happy') || name.contains('grateful') || name.contains('peace')) {
          list.add(SmartPrompt(
            text: 'You have been feeling ${mood.name.toLowerCase()}. How can you preserve this gentle light?',
            category: 'Deepening Joy',
            icon: '🌱',
          ));
        }
      }
    }

    // 3. Deep Self-Inquiry Prompts
    list.addAll(const [
      SmartPrompt(
        text: 'If you could send a 3-word message to yourself 5 years ago, what would it be?',
        category: 'Time Travel',
        icon: '⏳',
      ),
      SmartPrompt(
        text: 'What truth are you whispering to yourself that you haven’t said out loud yet?',
        category: 'Honest Truth',
        icon: '🪞',
      ),
      SmartPrompt(
        text: 'Describe a place where your nervous system feels completely at peace.',
        category: 'Sanctuary',
        icon: '🌲',
      ),
      SmartPrompt(
        text: 'What boundary or self-respect choice are you proud of maintaining recently?',
        category: 'Inner Strength',
        icon: '🛡️',
      ),
    ]);

    return list;
  }
}
