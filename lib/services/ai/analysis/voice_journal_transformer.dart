import '../core/ai_service.dart';
import '../core/ai_types.dart';

class StructuredVoiceEntry {
  const StructuredVoiceEntry({
    required this.title,
    required this.content,
    required this.detectedMood,
    required this.suggestedCategory,
    required this.takeaways,
  });

  final String title;
  final String content;
  final String detectedMood;
  final String suggestedCategory;
  final List<String> takeaways;
}

/// Transforms spoken stream-of-consciousness thought into an elegant structured diary entry.
class VoiceJournalTransformer {
  const VoiceJournalTransformer(this._aiService);

  final AIService? _aiService;

  Future<StructuredVoiceEntry> transform({
    required String rawTranscript,
    required DateTime date,
  }) async {
    final fallback = _generateFallback(rawTranscript);

    if (_aiService == null || !_aiService.isConfigured || rawTranscript.trim().isEmpty) {
      return fallback;
    }

    try {
      final prompt = '''
Spoken Voice Journal Transcript:
"$rawTranscript"

Please transform this into a well-crafted, vintage personal diary entry.
Output strict JSON formatted as:
{
  "title": "A short, evocative, literary title for this entry",
  "content": "The beautifully structured diary entry in elegant, thoughtful paragraphs preserving the speaker's original voice and raw sentiment.",
  "detectedMood": "Happy | Peaceful | Grateful | Normal | Anxious | Sad | Excited",
  "suggestedCategory": "Personal | Daily | Work | Goals | Ideas | Memories",
  "takeaways": [
    "Key takeaway or realization 1",
    "Key takeaway or realization 2"
  ]
}
''';

      final jsonResult = await _aiService.generateJSON(AIJsonRequest(
        prompt: prompt,
        task: AITask.summarization,
        systemPrompt: '''
You are Safina, an empathetic AI diary ghostwriter in Dear Diary.
Organize spoken stream-of-consciousness speech into a warm, beautifully structured, reflective journal entry.
Fix stuttering, verbal fillers ("um", "like", "you know"), and structure into clean paragraphs.
Keep the author's authentic perspective and emotional truth.
Output ONLY strict JSON.
''',
        temperature: 0.3,
      ));

      final title = jsonResult['title'] as String? ?? fallback.title;
      final content = jsonResult['content'] as String? ?? fallback.content;
      final mood = jsonResult['detectedMood'] as String? ?? fallback.detectedMood;
      final cat = jsonResult['suggestedCategory'] as String? ?? fallback.suggestedCategory;
      final takeaways = (jsonResult['takeaways'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          fallback.takeaways;

      return StructuredVoiceEntry(
        title: title,
        content: content,
        detectedMood: mood,
        suggestedCategory: cat,
        takeaways: takeaways,
      );
    } catch (_) {
      return fallback;
    }
  }

  StructuredVoiceEntry _generateFallback(String raw) {
    final trimmed = raw.trim();
    final firstLine = trimmed.split('\n').first;
    final title = firstLine.length > 35 ? '${firstLine.substring(0, 35)}...' : firstLine;

    return StructuredVoiceEntry(
      title: title.isEmpty ? 'Voice Reflection' : title,
      content: trimmed.isEmpty ? 'Spoken voice note recorded in Dear Diary.' : trimmed,
      detectedMood: 'Peaceful',
      suggestedCategory: 'Daily',
      takeaways: const ['Captured via voice journaling.'],
    );
  }
}
