import '../core/json_validator.dart';

/// Schema definitions and validation for AI Diary Analysis (Task 20).
abstract final class AnalysisSchemas {
  /// Schema hint sent to LLM in system prompt.
  static const String analysisSchemaHint = '''
{
  "summary": "Concise 2-4 sentence summary of the period",
  "importantMemories": ["Important event or memory 1", "Memory 2"],
  "recurringTopics": ["Topic 1", "Topic 2"],
  "goalsMentioned": ["Goal 1", "Goal 2"],
  "writingPatterns": "Observed reflection habits, time of writing, or expressive style",
  "moodObservations": "Emotional tone and observed shifts over the period",
  "highlights": ["Key peak highlight 1", "Highlight 2"],
  "unfinishedThoughts": ["Topic or thought mentioned but left open"],
  "questionsToThinkAbout": ["Reflective question 1", "Reflective question 2"]
}
''';

  /// Validates and normalizes raw JSON returned by LLM into clean, typed structure.
  static Map<String, dynamic> validateAnalysisJson(Map<String, dynamic> raw) {
    return {
      'summary': JsonValidator.optionalString(raw, 'summary') ??
          'Summary for this period.',
      'importantMemories': JsonValidator.optionalStringList(raw, 'importantMemories'),
      'recurringTopics': JsonValidator.optionalStringList(raw, 'recurringTopics'),
      'goalsMentioned': JsonValidator.optionalStringList(raw, 'goalsMentioned'),
      'writingPatterns': JsonValidator.optionalString(raw, 'writingPatterns') ??
          'No distinctive writing patterns observed.',
      'moodObservations': JsonValidator.optionalString(raw, 'moodObservations') ??
          'Consistent and reflective emotional tone.',
      'highlights': JsonValidator.optionalStringList(raw, 'highlights'),
      'unfinishedThoughts': JsonValidator.optionalStringList(raw, 'unfinishedThoughts'),
      'questionsToThinkAbout': JsonValidator.optionalStringList(raw, 'questionsToThinkAbout'),
    };
  }
}
