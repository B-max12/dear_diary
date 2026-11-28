import '../core/ai_service.dart';
import '../core/ai_types.dart';

/// Interprets dreams through reflective psychological and symbolic inquiry.
class DreamInterpreter {
  const DreamInterpreter(this._aiService);

  final AIService? _aiService;

  Future<String> interpret({
    required String dreamContent,
    required List<String> symbols,
    required bool isLucid,
  }) async {
    final fallback = _generateFallback(dreamContent, symbols, isLucid);

    if (_aiService == null || !_aiService.isConfigured) {
      return fallback;
    }

    try {
      final prompt = '''
Dream Narrative:
"$dreamContent"

Selected Symbols/Themes: ${symbols.isEmpty ? 'None specified' : symbols.join(', ')}
Lucid Dream: ${isLucid ? 'Yes (conscious inside dream)' : 'No'}

Please provide a thoughtful, reflective psychoanalytic dream interpretation.
Guidelines:
1. Speak warmly like Safina, a compassionate vintage journaling companion.
2. Explore what emotions, tensions, or hopes this dream might be highlighting.
3. Suggest 1 gentle question for the dreamer to contemplate in waking life.
4. Keep the response to 2-3 focused paragraphs. Never diagnose or claim medical omniscience.
''';

      final response = await _aiService.generateText(AIGenerateRequest(
        prompt: prompt,
        task: AITask.summarization,
        systemPrompt: '''
You are Safina, an empathetic dream analyst and reflective diary companion.
Interpret dreams using reflective psychology (Jungian symbolism, emotional processing, cognitive consolidation).
Maintain humility, warmth, and literary elegance.
''',
        temperature: 0.5,
      ));

      if (response.text.trim().isNotEmpty) {
        return response.text.trim();
      }
      return fallback;
    } catch (_) {
      return fallback;
    }
  }

  String _generateFallback(
    String content,
    List<String> symbols,
    bool isLucid,
  ) {
    final buffer = StringBuffer();
    buffer.writeln(
        'Dreams are the mind’s evening poetry — a safe theater where the subconscious organizes daytime emotions.');

    if (symbols.isNotEmpty) {
      buffer.writeln(
          '\nThe presence of themes like ${symbols.join(", ")} suggests your mind was exploring transitions, emotional depths, or areas where you are craving greater clarity.');
    } else {
      buffer.writeln(
          '\nThis dream appears to process an unspoken tension or a subtle yearning from your waking life.');
    }

    if (isLucid) {
      buffer.writeln(
          '\nBecause you achieved lucidity in this dream, you possessed an active bridge between waking awareness and deep instinct. This reflects rising inner agency.');
    }

    buffer.writeln(
        '\nContemplation for today: What feeling lingered with you in the first sixty seconds after waking up? Often, that lingering emotion is the dream’s true message.');

    return buffer.toString();
  }
}
