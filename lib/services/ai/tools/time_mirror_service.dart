import '../../../domain/entities/diary_entry.dart';
import '../core/ai_service.dart';
import '../core/ai_types.dart';
import '../core/output_cleaner.dart';

/// Represents a single turn in the Time Mirror dialogue between Past and Present self.
class MirrorDialogueTurn {
  final bool isPastSelf; // True = Past Self, False = Present Self / Safina
  final String speakerName;
  final String message;
  final DateTime entryDate;

  const MirrorDialogueTurn({
    required this.isPastSelf,
    required this.speakerName,
    required this.message,
    required this.entryDate,
  });
}

/// Time Mirror Session containing the reconstructed dialogue and Safina's mediation.
class TimeMirrorSession {
  final DiaryEntry historicalEntry;
  final String historicalContextSummary;
  final List<MirrorDialogueTurn> dialogue;
  final String safinaMediation;
  final bool isAIGenerated;

  const TimeMirrorSession({
    required this.historicalEntry,
    required this.historicalContextSummary,
    required this.dialogue,
    required this.safinaMediation,
    this.isAIGenerated = false,
  });
}

/// Service enabling the Time Mirror: an introspective split-reflection dialogue
/// between the writer's past self from an earlier entry and their present self today.
class TimeMirrorService {
  final AIService? _aiService;

  const TimeMirrorService([this._aiService]);

  /// Constructs an introspective Time Mirror session from an earlier entry,
  /// powered by Safina AI when available.
  Future<TimeMirrorSession> initiateSession({
    required DiaryEntry pastEntry,
    required String presentThoughts,
  }) async {
    final pastText = pastEntry.plainTextContent;
    final pastDate = pastEntry.entryDate;

    // Past Self core expression
    final pastSnippet = pastText.length > 200 ? '${pastText.substring(0, 200)}...' : pastText;

    // Fallback baseline summary & dialogue
    final fallbackSummary =
        'On ${pastDate.day}/${pastDate.month}/${pastDate.year}, your mind was heavily occupied with:\n'
        '“$pastSnippet”';

    final effectivePresentText = presentThoughts.trim().isNotEmpty
        ? presentThoughts.trim()
        : 'Looking back now, I see how much we worried about things that eventually resolved or changed with time.';

    final fallbackDialogue = <MirrorDialogueTurn>[
      MirrorDialogueTurn(
        isPastSelf: true,
        speakerName: 'Past You (${pastDate.day}/${pastDate.month}/${pastDate.year})',
        message: pastText,
        entryDate: pastDate,
      ),
      MirrorDialogueTurn(
        isPastSelf: false,
        speakerName: 'Present You (Today)',
        message: effectivePresentText,
        entryDate: DateTime.now(),
      ),
    ];

    final fallbackMediation =
        'Safina Reflection:\n'
        'Notice how your past self spoke from the midst of uncertainty, whereas your present self speaks '
        'with the quiet wisdom of survival and the passage of time. '
        'Whatever you are carrying today will one day be viewed with the exact same peace.';

    if (_aiService == null || !_aiService.isConfigured) {
      return TimeMirrorSession(
        historicalEntry: pastEntry,
        historicalContextSummary: OutputCleaner.clean(fallbackSummary),
        dialogue: fallbackDialogue.map((d) => MirrorDialogueTurn(
          isPastSelf: d.isPastSelf,
          speakerName: d.speakerName,
          message: OutputCleaner.clean(d.message),
          entryDate: d.entryDate,
        )).toList(),
        safinaMediation: OutputCleaner.clean(fallbackMediation),
        isAIGenerated: false,
      );
    }

    try {
      final prompt = '''
Past Journal Entry Date: ${pastDate.year}-${pastDate.month}-${pastDate.day}
Past Journal Entry Title: ${pastEntry.title ?? 'Untitled'}
Past Journal Entry Content:
"""
$pastText
"""

Present User's Reflections Today:
"""
${presentThoughts.trim().isNotEmpty ? presentThoughts.trim() : '(User did not write notes today; generate an empathetic response from Present Self looking back)'}
"""

Task:
You are Safina, conducting an emotional Time Mirror session.
Bridge the gap between who the writer was on that day in the past and who they are standing here today.

Output strict JSON with these keys:
{
  "historicalContextSummary": "1-2 perceptive sentences highlighting the core emotional atmosphere and concern of that past day.",
  "presentSelfMessage": "A compassionate message from the Present Self to the Past Self reflecting on how those past feelings have unfolded or healed.",
  "safinaMediation": "2-3 paragraphs of profound Safina wisdom meditating on time, emotional growth, resilience, and reassurance."
}
''';

      final jsonResult = await _aiService.generateJSON(AIJsonRequest(
        prompt: prompt,
        task: AITask.reasoning,
        systemPrompt: '''
You are Safina, the compassionate AI confidante in Dear Diary.
You weave deeply personal, literary, and heartfelt reflections that connect the author's past self with their present self.
Output strict JSON ONLY.
''',
        temperature: 0.7,
      ));

      final aiSummary = jsonResult['historicalContextSummary'] as String?;
      final aiPresentMessage = jsonResult['presentSelfMessage'] as String?;
      final aiMediation = jsonResult['safinaMediation'] as String?;

      final dialogue = <MirrorDialogueTurn>[
        MirrorDialogueTurn(
          isPastSelf: true,
          speakerName: 'Past You (${pastDate.day}/${pastDate.month}/${pastDate.year})',
          message: pastText,
          entryDate: pastDate,
        ),
        MirrorDialogueTurn(
          isPastSelf: false,
          speakerName: 'Present You (Today)',
          message: (presentThoughts.trim().isNotEmpty)
              ? presentThoughts.trim()
              : (aiPresentMessage?.isNotEmpty == true ? aiPresentMessage! : effectivePresentText),
          entryDate: DateTime.now(),
        ),
      ];

      return TimeMirrorSession(
        historicalEntry: pastEntry,
        historicalContextSummary: OutputCleaner.clean(aiSummary ?? fallbackSummary),
        dialogue: dialogue.map((d) => MirrorDialogueTurn(
          isPastSelf: d.isPastSelf,
          speakerName: d.speakerName,
          message: OutputCleaner.clean(d.message),
          entryDate: d.entryDate,
        )).toList(),
        safinaMediation: OutputCleaner.clean(aiMediation ?? fallbackMediation),
        isAIGenerated: true,
      );
    } catch (_) {
      return TimeMirrorSession(
        historicalEntry: pastEntry,
        historicalContextSummary: OutputCleaner.clean(fallbackSummary),
        dialogue: fallbackDialogue.map((d) => MirrorDialogueTurn(
          isPastSelf: d.isPastSelf,
          speakerName: d.speakerName,
          message: OutputCleaner.clean(d.message),
          entryDate: d.entryDate,
        )).toList(),
        safinaMediation: OutputCleaner.clean(fallbackMediation),
        isAIGenerated: false,
      );
    }
  }
}
