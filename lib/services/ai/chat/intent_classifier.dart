import '../core/ai_service.dart';
import '../core/ai_types.dart';

/// Categories of intent for chatbot user queries.
enum ChatIntent {
  search,
  summarize,
  analyze,
  statistics,
  navigate,
  update,
  delete,
  export_,
  featureHelp,
  general,
}

/// Structured outcome of intent classification.
class IntentClassification {
  const IntentClassification({
    required this.intent,
    this.confidence = 1.0,
    this.parameters = const {},
  });

  final ChatIntent intent;
  final double confidence;
  final Map<String, dynamic> parameters;
}

/// AI-powered intent classifier with robust rule-based fallback heuristics.
class IntentClassifier {
  const IntentClassifier({AIService? aiService}) : _aiService = aiService;

  final AIService? _aiService;

  /// Classifies user message into a [ChatIntent] with parameters.
  Future<IntentClassification> classify(String message) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      return const IntentClassification(intent: ChatIntent.general);
    }

    // Try AI classification first if configured
    if (_aiService != null && _aiService.primaryProvider.isConfigured) {
      try {
        final result = await _classifyWithAi(trimmed);
        if (result != null) return result;
      } catch (_) {
        // Fall through to deterministic heuristics
      }
    }

    return classifyWithHeuristics(trimmed);
  }

  Future<IntentClassification?> _classifyWithAi(String message) async {
    const systemPrompt = '''
You are an intent classifier for a personal diary app assistant.
Categorize the user's message into exactly one of these intents:
- search: Looking up specific past memories, topics, or moments
- summarize: Requesting a summary of a period (e.g. week, month, specific date)
- analyze: Asking about patterns, habits, trends, or reflections
- statistics: Inquiring about counts, word metrics, streaks, or numbers
- navigate: Asking to open or show a specific entry
- update: Requesting to edit, modify, append to, or change an existing entry
- delete: Requesting to delete, remove, or trash an entry
- export: Asking to export data, print, or download PDF
- featureHelp: Asking about app features, how the app works, or how to use a specific capability
- general: General conversation, greeting, life reflection

Output ONLY valid JSON:
{
  "intent": "search|summarize|analyze|statistics|navigate|update|delete|export|featureHelp|general",
  "confidence": 0.95,
  "topic": "extracted topic or null",
  "date": "extracted ISO date or null"
}
''';

    final res = await _aiService!.generateJSON(AIJsonRequest(
      prompt: message,
      task: AITask.classification,
      systemPrompt: systemPrompt,
      temperature: 0.1,
    ));

    final rawIntent = res['intent']?.toString().toLowerCase().trim();
    final intent = _mapStringToIntent(rawIntent);
    final confidence = (res['confidence'] as num?)?.toDouble() ?? 0.85;

    final params = <String, dynamic>{
      if (res['topic'] != null) 'topic': res['topic'],
      if (res['date'] != null) 'date': res['date'],
    };

    return IntentClassification(
      intent: intent,
      confidence: confidence,
      parameters: params,
    );
  }

  /// Rule-based heuristics for fast, offline, or fallback intent classification.
  static IntentClassification classifyWithHeuristics(String message) {
    final lower = message.toLowerCase();

    // 1. Destructive actions
    if (RegExp(r'\b(delete|trash|remove|discard)\b').hasMatch(lower) &&
        RegExp(r'\b(entry|diary|journal|note|post)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.delete, confidence: 0.9);
    }

    // 2. Edit / update actions
    if (RegExp(r'\b(edit|change|update|rename|append|rewrite|fix grammar)\b').hasMatch(lower) &&
        RegExp(r'\b(entry|title|mood|category|text|paragraph)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.update, confidence: 0.9);
    }

    // 3. Navigation
    if (RegExp(r'\b(go to|open|show me|view)\b').hasMatch(lower) &&
        RegExp(r'\b(entry|journal|page)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.navigate, confidence: 0.85);
    }

    // 4. Statistics
    if (RegExp(r'\b(how many|stats|statistics|word count|total entries|streak)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.statistics, confidence: 0.9);
    }

    // 5. Summarization
    if (RegExp(r'\b(summarize|summary|overview|recap)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.summarize, confidence: 0.85);
    }

    // 6. Pattern analysis
    if (RegExp(r'\b(pattern|patterns|recurring|habit|habits|trend|trends|insights?)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.analyze, confidence: 0.85);
    }

    // 7. Export
    if (RegExp(r'\b(export|pdf|backup|download|print)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.export_, confidence: 0.9);
    }

    // 8. App Features / Guide Help
    if (RegExp(r'\b(feature|features|guide|how to use|what can you do|how does.*work|help me with|app guide|what is this app|what features)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.featureHelp, confidence: 0.95);
    }

    // 9. Search questions
    if (RegExp(r'\b(what did i|when did i|did i ever|find|search|where did i|tell me about)\b').hasMatch(lower)) {
      return const IntentClassification(intent: ChatIntent.search, confidence: 0.8);
    }

    return const IntentClassification(intent: ChatIntent.general, confidence: 0.5);
  }

  static ChatIntent _mapStringToIntent(String? val) {
    return switch (val) {
      'search' => ChatIntent.search,
      'summarize' => ChatIntent.summarize,
      'analyze' => ChatIntent.analyze,
      'statistics' => ChatIntent.statistics,
      'navigate' => ChatIntent.navigate,
      'update' => ChatIntent.update,
      'delete' => ChatIntent.delete,
      'export' || 'export_' => ChatIntent.export_,
      'featurehelp' || 'features' || 'guide' => ChatIntent.featureHelp,
      _ => ChatIntent.general,
    };
  }
}
